import { ApiPropertyOptional } from '@nestjs/swagger';
export enum EventMediaType {
  image = 'image',
  video = 'video',
}

export class UpdateEventDto {
  @ApiPropertyOptional()
  title?: string;

  @ApiPropertyOptional()
  description?: string;

  @ApiPropertyOptional()
  mediaUrl?: string;

  @ApiPropertyOptional({ enum: EventMediaType })
  mediaType?: EventMediaType;

  @ApiPropertyOptional()
  templateId?: string;

  @ApiPropertyOptional()
  location?: string;

  @ApiPropertyOptional()
  startTime?: string;

  @ApiPropertyOptional()
  endTime?: string;
}