import type { PromptOptions } from '@earendil-works/pi-coding-agent';

import type { TimelineAttachment } from '../transport/events.js';

export interface MessageAttachmentMetadata {
  readonly displayText: string;
  readonly attachments: TimelineAttachment[];
}

export type PromptImage = NonNullable<PromptOptions['images']>[number];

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
