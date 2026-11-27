import { open, stat } from 'node:fs/promises';
import { basename } from 'node:path';
import { TextDecoder } from 'node:util';

import type { PromptOptions } from '@earendil-works/pi-coding-agent';

import { resolveSafeWorkspacePath } from '../files/file-service.js';
import { ServiceError } from '../settings/provider-service.js';
import type { TimelineAttachment } from '../transport/events.js';

export const ATTACHMENT_METADATA_TYPE = 'qingluan:message-attachments';

const MAX_ATTACHMENTS = 6;
const MAX_IMAGE_BYTES = 10 * 1024 * 1024;
const MAX_TEXT_ATTACHMENT_BYTES = 256 * 1024;
const MAX_TOTAL_ATTACHMENT_BYTES = 20 * 1024 * 1024;
const MAX_FILE_REFS = 8;
const MAX_FILE_REF_BYTES = 64 * 1024;

export interface IncomingAttachment {
  readonly name: string;
  readonly kind: 'image' | 'text';
  readonly mimeType: string;
  readonly data?: string;
  readonly textContent?: string;
  readonly size: number;
}

export interface MessageAttachmentMetadata {
  readonly displayText: string;
  readonly attachments: TimelineAttachment[];
}

export type PromptImage = NonNullable<PromptOptions['images']>[number];

export interface PreparedMessage {
  readonly promptText: string;
  readonly images: PromptImage[];
  readonly attachments: TimelineAttachment[];
  readonly metadata: MessageAttachmentMetadata | null;
  readonly titleText: string;
}

interface FileReferenceContent {
  readonly path: string;
  readonly content: string;
  readonly size: number;
  readonly truncated: boolean;
  readonly bytesRead: number;
}

const TEXT_MIME_TYPES = new Set([
  'application/json',
  'application/javascript',
  'application/typescript',
  'application/xml',
  'application/yaml',
  'application/x-yaml',
  'application/toml',
  'image/svg+xml',
]);

function unsupportedAttachment(message: string): never {
  throw new ServiceError(400, 'unsupported_attachment', message);
}

function safeAttachmentName(rawName: unknown): string {
  if (typeof rawName !== 'string' || !rawName.trim()) {
    return unsupportedAttachment('附件名称无效');
  }
  const name = basename(rawName.trim().replaceAll('\\', '/'));
  if (!name || name === '.' || name === '..') {
    return unsupportedAttachment('附件名称无效');
  }
  return name;
}

function isTextMimeType(mimeType: string): boolean {
  return mimeType.startsWith('text/') || TEXT_MIME_TYPES.has(mimeType);
}

function hasTextBinaryBytes(bytes: Buffer): boolean {
  return bytes.some(
    (byte) =>
      byte <= 0x08 ||
      byte === 0x0b ||
      byte === 0x0c ||
      (byte >= 0x0e && byte <= 0x1f),
  );
}

function decodeText(bytes: Buffer, allowIncompleteTail = false): string {
  if (hasTextBinaryBytes(bytes)) {
    throw new ServiceError(
      400,
      'binary_file_not_supported',
      '不支持读取二进制文件',
    );
  }
  try {
    return new TextDecoder('utf-8', { fatal: true, ignoreBOM: true }).decode(
      bytes,
      { stream: allowIncompleteTail },
    );
  } catch {
    throw new ServiceError(
      400,
      'binary_file_not_supported',
      '文件内容不是有效的 UTF-8 文本',
    );
  }
}

function verifyImageBytes(bytes: Buffer, mimeType: string): void {
  const isPng =
    bytes.length >= 8 &&
    bytes.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]));
  const isJpeg =
    bytes.length >= 3 &&
    bytes[0] === 0xff &&
    bytes[1] === 0xd8 &&
    bytes[2] === 0xff;
  const isGif =
    bytes.length >= 6 &&
    (bytes.subarray(0, 6).toString('ascii') === 'GIF87a' ||
      bytes.subarray(0, 6).toString('ascii') === 'GIF89a');
  const isWebp =
    bytes.length >= 12 &&
    bytes.subarray(0, 4).toString('ascii') === 'RIFF' &&
    bytes.subarray(8, 12).toString('ascii') === 'WEBP';
  const matches =
    (mimeType === 'image/png' && isPng) ||
    (mimeType === 'image/jpeg' && isJpeg) ||
    (mimeType === 'image/gif' && isGif) ||
    (mimeType === 'image/webp' && isWebp);
  if (!matches) unsupportedAttachment('图片格式与文件内容不匹配');
}

function decodeBase64Image(attachment: IncomingAttachment): PromptImage {
  const mimeType = attachment.mimeType.toLowerCase().trim();
  const encoded = attachment.data;
  if (
    typeof encoded !== 'string' ||
    encoded.length === 0 ||
    encoded.length > Math.ceil((MAX_IMAGE_BYTES * 4) / 3) + 4
  ) {
    return unsupportedAttachment('图片数据无效');
  }
  const bytes = Buffer.from(encoded, 'base64');
  if (bytes.length === 0 || bytes.length > MAX_IMAGE_BYTES) {
    return unsupportedAttachment('图片不能超过 10 MiB');
  }
  if (bytes.toString('base64') !== encoded) {
    return unsupportedAttachment('图片数据无效');
  }
  verifyImageBytes(bytes, mimeType);
  return { type: 'image', data: encoded, mimeType };
}

function decodeTextAttachment(attachment: IncomingAttachment): string {
  const mimeType = attachment.mimeType.toLowerCase().trim();
  if (!isTextMimeType(mimeType) || typeof attachment.textContent !== 'string') {
    return unsupportedAttachment('不支持此附件格式');
  }
  const bytes = Buffer.from(attachment.textContent, 'utf8');
  if (bytes.toString('utf8') !== attachment.textContent) {
    return unsupportedAttachment('文本附件不是有效的 UTF-8');
  }
  if (bytes.length > MAX_TEXT_ATTACHMENT_BYTES) {
    return unsupportedAttachment('文本附件不能超过 256 KiB');
  }
  if (hasTextBinaryBytes(bytes)) {
    return unsupportedAttachment('文本附件包含二进制数据');
  }
  return attachment.textContent;
}

function validateSize(size: unknown): void {
  if (typeof size !== 'number' || !Number.isSafeInteger(size) || size < 0) {
    unsupportedAttachment('附件大小无效');
  }
}

function validateIncomingAttachments(
  input: readonly IncomingAttachment[] | undefined,
): { images: PromptImage[]; attachments: TimelineAttachment[]; bytes: number } {
  if (input === undefined) return { images: [], attachments: [], bytes: 0 };
  if (!Array.isArray(input) || input.length > MAX_ATTACHMENTS) {
    return unsupportedAttachment('每条消息最多添加 6 个附件');
  }
  const images: PromptImage[] = [];
  const attachments: TimelineAttachment[] = [];
  let bytes = 0;
  for (const item of input) {
    if (!item || typeof item !== 'object') {
      return unsupportedAttachment('附件数据无效');
    }
    const name = safeAttachmentName(item.name);
    validateSize(item.size);
    if (typeof item.mimeType !== 'string') {
      return unsupportedAttachment('附件格式无效');
    }
    const mimeType = item.mimeType.toLowerCase().trim();
    if (item.kind === 'image') {
      const image = decodeBase64Image({ ...item, name, mimeType });
      const size = Buffer.byteLength(image.data, 'base64');
      bytes += size;
      images.push(image);
      attachments.push({ name, kind: 'image', mimeType, size });
      continue;
    }
    if (item.kind === 'text') {
      const textContent = decodeTextAttachment({ ...item, name, mimeType });
      const size = Buffer.byteLength(textContent, 'utf8');
      bytes += size;
      attachments.push({ name, kind: 'text', mimeType, size });
      continue;
    }
    return unsupportedAttachment('不支持此附件格式');
  }
  if (bytes > MAX_TOTAL_ATTACHMENT_BYTES) {
    return unsupportedAttachment('单条消息附件总大小不能超过 20 MiB');
  }
  return { images, attachments, bytes };
}

async function readFileReference(
  workspaceRoot: string,
  filePath: string,
): Promise<FileReferenceContent> {
  const safePath = await resolveSafeWorkspacePath(workspaceRoot, filePath);
  const info = await stat(safePath);
  if (!info.isFile()) {
    throw new ServiceError(400, 'unsupported_attachment', '引用路径不是文件');
  }
  const handle = await open(safePath, 'r');
  try {
    const size = Math.min(info.size, MAX_FILE_REF_BYTES);
    const buffer = Buffer.alloc(size);
    const { bytesRead } =
      size > 0 ? await handle.read(buffer, 0, size, 0) : { bytesRead: 0 };
    const contentBytes = buffer.subarray(0, bytesRead);
    const truncated = info.size > MAX_FILE_REF_BYTES;
    const content = decodeText(contentBytes, truncated);
    return {
      path: filePath,
      content,
      size: info.size,
      truncated,
      bytesRead: contentBytes.length,
    };
  } finally {
    await handle.close();
  }
}

function validateFileRefs(fileRefs: readonly string[] | undefined): string[] {
  if (fileRefs === undefined) return [];
  if (
    !Array.isArray(fileRefs) ||
    fileRefs.length > MAX_FILE_REFS ||
    fileRefs.some((path) => typeof path !== 'string' || !path.trim())
  ) {
    throw new ServiceError(400, 'unsupported_attachment', '文件引用无效');
  }
  return fileRefs.map((path) => path.trim());
}

export async function prepareMessageAttachments(input: {
  text: string;
  attachments?: IncomingAttachment[];
  fileRefs?: string[];
  workspacePath?: string;
}): Promise<PreparedMessage> {
  const text = typeof input.text === 'string' ? input.text.trim() : '';
  const refs = validateFileRefs(input.fileRefs);
  const workspacePath = input.workspacePath;
  if (refs.length > 0 && !workspacePath) {
    throw new ServiceError(400, 'workspace_required', '文件引用需要工作区');
  }
  const incoming = validateIncomingAttachments(input.attachments);
  const fileContents: FileReferenceContent[] = [];
  for (const ref of refs) {
    fileContents.push(await readFileReference(workspacePath!, ref));
  }
  if (!text && incoming.attachments.length === 0 && refs.length === 0) {
    throw new ServiceError(400, 'empty_message', '消息内容不能为空');
  }

  const attachments = [
    ...incoming.attachments,
    ...fileContents.map((ref) => ({
      name: ref.path,
      kind: 'text' as const,
      mimeType: 'text/plain',
      size: ref.size,
    })),
  ];
  const promptParts: string[] = [];
  if (text) promptParts.push(text);
  if (!text && incoming.images.length > 0) {
    promptParts.push('请查看附件图片。');
  }
  for (const attachment of input.attachments ?? []) {
    if (attachment.kind !== 'text') continue;
    const name = safeAttachmentName(attachment.name);
    promptParts.push(
      `Attached text file: ${name}\n${attachment.textContent ?? ''}`,
    );
  }
  for (const ref of fileContents) {
    promptParts.push(
      `Referenced workspace file: ${ref.path}${ref.truncated ? ' (truncated at 64 KiB)' : ''}\n${ref.content}`,
    );
  }
  let promptText = promptParts.join('\n\n');
  if (/^\/skill:[^\s]+$/.test(text) && promptText !== text) {
    promptText = promptText.replace(text, `${text} `);
  }
  const firstAttachmentName = attachments[0]?.name ?? fileContents[0]?.path;
  const titleText =
    text ||
    (firstAttachmentName
      ? basename(firstAttachmentName.replaceAll('\\', '/'))
      : '新对话');
  const metadata =
    attachments.length > 0 ? { displayText: text, attachments } : null;
  return {
    promptText,
    images: incoming.images,
    attachments,
    metadata,
    titleText,
  };
}

export function isAttachmentMetadata(
  value: unknown,
): value is MessageAttachmentMetadata {
  if (!value || typeof value !== 'object') return false;
  const metadata = value as Partial<MessageAttachmentMetadata>;
  return (
    typeof metadata.displayText === 'string' &&
    Array.isArray(metadata.attachments) &&
    metadata.attachments.every(
      (attachment) =>
        attachment &&
        typeof attachment.name === 'string' &&
        (attachment.kind === 'image' || attachment.kind === 'text') &&
        typeof attachment.mimeType === 'string' &&
        typeof attachment.size === 'number',
    )
  );
}

export function imageAttachmentsFromContent(
  content: unknown,
): TimelineAttachment[] {
  const images = Array.isArray(content)
    ? content.filter((block): block is PromptImage =>
        Boolean(
          block &&
          typeof block === 'object' &&
          'type' in block &&
          block.type === 'image' &&
          'data' in block &&
          typeof block.data === 'string' &&
          'mimeType' in block &&
          typeof block.mimeType === 'string',
        ),
      )
    : [];
  return images.map((image, index) => ({
    name: `image-${index + 1}`,
    kind: 'image',
    mimeType: image.mimeType,
    data: image.data,
    size: Buffer.byteLength(image.data, 'base64'),
  }));
}

export function mapMessageAttachments(
  metadata: MessageAttachmentMetadata | undefined,
  content: unknown,
): TimelineAttachment[] {
  const images = imageAttachmentsFromContent(content);
  if (!metadata) return images;
  let imageIndex = 0;
  const attachments = metadata.attachments.map((attachment) => {
    if (attachment.kind !== 'image') return attachment;
    const image = images[imageIndex];
    imageIndex += 1;
    return image
      ? {
          ...attachment,
          mimeType: image.mimeType,
          data: image.data,
          size: image.size,
        }
      : attachment;
  });
  return [...attachments, ...images.slice(imageIndex)];
}
