import { basename } from 'node:path';
import { TextDecoder } from 'node:util';

import { resolveSafeWorkspacePath } from '../files/file-service.js';
import { readBoundedFile } from '../fs-utils.js';
import { ServiceError } from '../settings/provider-service.js';
import type { TimelineAttachment } from '../transport/events.js';
import type {
  MessageAttachmentMetadata,
  PromptImage,
} from './message-attachment-history.js';

export const ATTACHMENT_METADATA_TYPE = 'qingluan:message-attachments';

// 与 docs/protocol.md「消息附件与文件引用边界」保持一致，此处为权威校验。
const MAX_ATTACHMENTS = 6;
const MAX_IMAGE_BYTES = 10 * 1024 * 1024;
const MAX_TEXT_ATTACHMENT_BYTES = 256 * 1024;
const MAX_TOTAL_ATTACHMENT_BYTES = 20 * 1024 * 1024;
const MAX_FILE_REFS = 8;
const MAX_FILE_REF_KIB = 64;
const MAX_FILE_REF_BYTES = MAX_FILE_REF_KIB * 1024;

export interface IncomingAttachment {
  readonly name: string;
  readonly kind: 'image' | 'text';
  readonly mimeType: string;
  readonly data?: string;
  readonly textContent?: string;
  readonly size: number;
}

export interface PreparedMessage {
  readonly promptText: string;
  readonly images: PromptImage[];
  readonly attachments: TimelineAttachment[];
  readonly metadata: MessageAttachmentMetadata | null;
  readonly titleText: string;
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

function hasControlBinaryBytes(bytes: Buffer): boolean {
  return bytes.some(
    (b) => b <= 0x08 || b === 0x0b || b === 0x0c || (b >= 0x0e && b <= 0x1f),
  );
}

function binaryFileError(message: string): never {
  throw new ServiceError(400, 'binary_file_not_supported', message);
}

function decodeText(bytes: Buffer, allowIncompleteTail = false): string {
  if (hasControlBinaryBytes(bytes)) binaryFileError('不支持读取二进制文件');
  try {
    return new TextDecoder('utf-8', { fatal: true, ignoreBOM: true }).decode(
      bytes,
      { stream: allowIncompleteTail },
    );
  } catch {
    return binaryFileError('文件内容不是有效的 UTF-8 文本');
  }
}

const PNG_HEADER = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);

function verifyImageBytes(bytes: Buffer, mimeType: string): void {
  const gifSig =
    bytes.length >= 6 ? bytes.subarray(0, 6).toString('ascii') : '';
  const valid =
    (mimeType === 'image/png' &&
      bytes.length >= 8 &&
      bytes.subarray(0, 8).equals(PNG_HEADER)) ||
    (mimeType === 'image/jpeg' &&
      bytes.length >= 3 &&
      bytes[0] === 0xff &&
      bytes[1] === 0xd8 &&
      bytes[2] === 0xff) ||
    (mimeType === 'image/gif' &&
      (gifSig === 'GIF87a' || gifSig === 'GIF89a')) ||
    (mimeType === 'image/webp' &&
      bytes.length >= 12 &&
      bytes.subarray(0, 4).toString('ascii') === 'RIFF' &&
      bytes.subarray(8, 12).toString('ascii') === 'WEBP');
  if (!valid) unsupportedAttachment('图片格式与文件内容不匹配');
}

function decodeBase64Image(attachment: IncomingAttachment): PromptImage {
  const mimeType = attachment.mimeType.toLowerCase().trim();
  const encoded = attachment.data;
  const maxEncodedLen = Math.ceil((MAX_IMAGE_BYTES * 4) / 3) + 4;
  if (
    typeof encoded !== 'string' ||
    !encoded ||
    encoded.length > maxEncodedLen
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
  const textContent = attachment.textContent;
  const isText = mimeType.startsWith('text/') || TEXT_MIME_TYPES.has(mimeType);
  if (!isText || typeof textContent !== 'string') {
    return unsupportedAttachment('不支持此附件格式');
  }
  const bytes = Buffer.from(textContent, 'utf8');
  if (bytes.toString('utf8') !== textContent) {
    return unsupportedAttachment('文本附件不是有效的 UTF-8');
  }
  if (bytes.length > MAX_TEXT_ATTACHMENT_BYTES) {
    return unsupportedAttachment('文本附件不能超过 256 KiB');
  }
  if (hasControlBinaryBytes(bytes)) {
    return unsupportedAttachment('文本附件包含二进制数据');
  }
  return textContent;
}

function validateIncomingAttachments(
  input: readonly IncomingAttachment[] | undefined,
): {
  images: PromptImage[];
  attachments: TimelineAttachment[];
  textParts: string[];
} {
  if (input === undefined) {
    return { images: [], attachments: [], textParts: [] };
  }
  if (!Array.isArray(input) || input.length > MAX_ATTACHMENTS) {
    return unsupportedAttachment('每条消息最多添加 6 个附件');
  }
  const images: PromptImage[] = [];
  const attachments: TimelineAttachment[] = [];
  const textParts: string[] = [];
  let bytes = 0;
  for (const item of input) {
    if (!item || typeof item !== 'object')
      return unsupportedAttachment('附件数据无效');
    const name = safeAttachmentName(item.name);
    if (!Number.isSafeInteger(item.size) || item.size < 0) {
      return unsupportedAttachment('附件大小无效');
    }
    if (typeof item.mimeType !== 'string')
      return unsupportedAttachment('附件格式无效');
    const mimeType = item.mimeType.toLowerCase().trim();
    if (item.kind !== 'image' && item.kind !== 'text') {
      return unsupportedAttachment('不支持此附件格式');
    }
    const size =
      item.kind === 'image'
        ? (() => {
            const img = decodeBase64Image({ ...item, name, mimeType });
            images.push(img);
            return Buffer.byteLength(img.data, 'base64');
          })()
        : (() => {
            const txt = decodeTextAttachment({ ...item, name, mimeType });
            textParts.push(`Attached text file: ${name}\n${txt}`);
            return Buffer.byteLength(txt, 'utf8');
          })();
    bytes += size;
    attachments.push({ name, kind: item.kind, mimeType, size });
  }
  if (bytes > MAX_TOTAL_ATTACHMENT_BYTES) {
    return unsupportedAttachment('单条消息附件总大小不能超过 20 MiB');
  }
  return { images, attachments, textParts };
}

function validateFileRefs(fileRefs: readonly string[] | undefined): string[] {
  if (fileRefs === undefined) return [];
  if (
    !Array.isArray(fileRefs) ||
    fileRefs.length > MAX_FILE_REFS ||
    fileRefs.some((p) => typeof p !== 'string' || !p.trim())
  ) {
    unsupportedAttachment('文件引用无效');
  }
  return fileRefs.map((p) => p.trim());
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
  const fileContents = await Promise.all(
    refs.map(async (filePath) => {
      const safePath = await resolveSafeWorkspacePath(workspacePath!, filePath);
      const file = await readBoundedFile(safePath, MAX_FILE_REF_BYTES, {
        code: 'unsupported_attachment',
        message: '引用路径不是文件',
      });
      return {
        path: filePath,
        content: decodeText(file.buffer, file.truncated),
        size: file.size,
        truncated: file.truncated,
      };
    }),
  );
  if (!text && incoming.attachments.length === 0 && refs.length === 0) {
    throw new ServiceError(400, 'empty_message', '消息内容不能为空');
  }

  const attachments: TimelineAttachment[] = [
    ...incoming.attachments,
    ...fileContents.map((ref) => ({
      name: ref.path,
      kind: 'text' as const,
      mimeType: 'text/plain',
      size: ref.size,
    })),
  ];
  const promptParts = [
    ...(text ? [text] : incoming.images.length > 0 ? ['请查看附件图片。'] : []),
    ...incoming.textParts,
    ...fileContents.map(
      (r) =>
        `Referenced workspace file: ${r.path}${r.truncated ? ` (truncated at ${MAX_FILE_REF_KIB} KiB)` : ''}\n${r.content}`,
    ),
  ];
  let promptText = promptParts.join('\n\n');
  if (/^\/skill:[^\s]+$/.test(text) && promptText !== text) {
    promptText = promptText.replace(text, `${text} `);
  }
  const titleText = text || basename(attachments[0].name.replaceAll('\\', '/'));
  return {
    promptText,
    images: incoming.images,
    attachments,
    metadata:
      attachments.length > 0 ? { displayText: text, attachments } : null,
    titleText,
  };
}
