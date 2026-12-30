import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  IsArray,
  IsDateString,
  IsEnum,
  IsNotEmpty,
  IsNumber,
  IsOptional,
  IsString,
  IsUrl,
  MaxLength,
  ValidateNested,
} from 'class-validator';

export enum MediaTypeDto {
  IMAGE = 'image',
  VIDEO = 'video',
}

export enum StickerTypeDto {
  REGISTRATION_LINK = 'registration_link',
  SPEAKER_BIO = 'speaker_bio',
  PRODUCT_LINK = 'product_link',
  INFO_POPUP = 'info_popup',
}

export class StickerDto {
  @ApiProperty({ enum: StickerTypeDto, default: StickerTypeDto.REGISTRATION_LINK })
  @IsEnum(StickerTypeDto)
  type!: StickerTypeDto;

  @ApiProperty({ example: 'Register Now' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(100)
  label!: string;

  @ApiPropertyOptional({ example: 'https://forms.gle/example' })
  @IsOptional()
  @IsUrl()
  targetUrl?: string;

  @ApiPropertyOptional({ example: 'Event schedule details...' })
  @IsOptional()
  @IsString()
  popupContent?: string;

  @ApiPropertyOptional({ example: 0.5 })
  @IsOptional()
  @IsNumber()
  posX?: number;

  @ApiPropertyOptional({ example: 0.7 })
  @IsOptional()
  @IsNumber()
  posY?: number;
}

export class CreateEventDto {
  @ApiProperty({ example: 'UTM AI Hackathon 2026' })
  @IsString()
  @IsNotEmpty()
  @MaxLength(150)
  title!: string;

  @ApiProperty({ example: 'Join us for a 24-hour hackathon!' })
  @IsString()
  @IsNotEmpty()
  description!: string;

  @ApiProperty({
    example:
      'https://yyuswgbbfdgfirmwbhxl.supabase.co/storage/v1/object/public/event-media/posters/poster.jpg',
  })
  @IsUrl()
  @IsNotEmpty()
  mediaUrl!: string;

  @ApiProperty({ enum: MediaTypeDto, default: MediaTypeDto.IMAGE })
  @IsEnum(MediaTypeDto)
  mediaType!: MediaTypeDto;

  @ApiPropertyOptional({ example: 'template_tech_01' })
  @IsOptional()
  @IsString()
  @MaxLength(50)
  templateId?: string;

  @ApiPropertyOptional({ example: 'Dewan Sultan Mizan, UTM JB' })
  @IsOptional()
  @IsString()
  @MaxLength(150)
  location?: string;

  @ApiPropertyOptional({ example: 'Hackathon' })
  @IsOptional()
  @IsString()
  @MaxLength(50)
  category?: string;

  @ApiProperty({ example: '2026-11-25T09:00:00.000Z' })
  @IsDateString()
  startTime!: string;

  @ApiProperty({ example: '2026-11-25T17:00:00.000Z' })
  @IsDateString()
  endTime!: string;

  @ApiPropertyOptional({ example: 'https://forms.gle/example' })
  @IsOptional()
  @IsUrl()
  registrationUrl?: string;

  @ApiPropertyOptional({ type: [StickerDto] })
  @IsOptional()
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => StickerDto)
  stickers?: StickerDto[];
}