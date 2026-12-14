import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  InternalServerErrorException,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { createClient, SupabaseClient } from '@supabase/supabase-js';
import { randomUUID } from 'crypto';
import { extname } from 'path';
import { sticker_type } from '../generated/prisma/enums.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { CreateEventDto } from './dto/create-event.dto.js';
import 'multer';

@Injectable()
export class EventsService {
  private readonly supabase: SupabaseClient;
  private readonly bucket = 'event-media';

  private readonly postSelect = {
    event_id: true,
    title: true,
    description: true,
    media_url: true,
    media_type: true,
    location: true,
    start_time: true,
    end_time: true,
    created_at: true,
    organizer_id: true,
    users: { select: { full_name: true } },
    event_stickers: {
      where: { type: sticker_type.registration_link },
      select: { label: true, target_url: true },
      take: 1,
    },
    _count: { select: { event_likes: true, event_comments: true } },
  } as const;

  constructor(
    private readonly prisma: PrismaService,
    private readonly config: ConfigService,
  ) {
    this.supabase = createClient(
      this.config.getOrThrow<string>('SUPABASE_URL'),
      this.config.getOrThrow<string>('SUPABASE_SERVICE_ROLE_KEY'),
    );
  }

  async list() {
    const posts = await this.prisma.events.findMany({
      orderBy: [{ start_time: 'asc' }, { created_at: 'desc' }],
      select: this.postSelect,
    });

    return posts.map((post) => this.toPost(post));
  }

  async get(eventId: string) {
    const post = await this.prisma.events.findUnique({
      where: { event_id: eventId },
      select: this.postSelect,
    });

    if (!post) throw new NotFoundException('Event post not found.');
    return this.toPost(post);
  }

  async uploadMedia(file: Express.Multer.File) {
    if (!file) {
      throw new BadRequestException('No media file provided.');
    }

    const isVideo = file.mimetype.startsWith('video/');
    const isImage = file.mimetype.startsWith('image/');
    if (!isImage && !isVideo) {
      throw new BadRequestException('Only image or video files are allowed.');
    }

    const ext = extname(file.originalname) || (isVideo ? '.mp4' : '.jpg');
    const filePath = `${isVideo ? 'videos' : 'posters'}/${randomUUID()}${ext}`;

    const { error } = await this.supabase.storage
      .from(this.bucket)
      .upload(filePath, file.buffer, {
        contentType: file.mimetype,
        upsert: false,
      });

    if (error) {
      throw new InternalServerErrorException(`Upload failed: ${error.message}`);
    }

    const { data } = this.supabase.storage
      .from(this.bucket)
      .getPublicUrl(filePath);

    return {
      mediaUrl: data.publicUrl,
      mediaType: isVideo ? 'video' : 'image',
    };
  }

  async createEvent(organizerId: string, dto: CreateEventDto) {
    const organizer = await this.prisma.users.findUnique({
      where: { user_id: organizerId },
      select: { role: true, is_banned: true, organization_approved: true, organization_suspended: true },
    });
    if (!organizer || organizer.role !== 'organizer' || organizer.is_banned || !organizer.organization_approved || organizer.organization_suspended) {
      throw new ForbiddenException('An approved, active organization account is required to publish posts.');
    }
    const start = new Date(dto.startTime);
    const end = new Date(dto.endTime);
    if (end <= start) {
      throw new BadRequestException('End time must be after start time.');
    }

    return this.prisma.events.create({
      data: {
        organizer_id: organizerId,
        title: dto.title.trim(),
        description: dto.description.trim(),
        media_url: dto.mediaUrl,
        media_type: dto.mediaType,
        template_id: dto.templateId,
        location: dto.location?.trim(),
        start_time: start,
        end_time: end,
      },
    });
  }

  private toPost(post: {
    event_id: string;
    title: string;
    description: string;
    media_url: string;
    media_type: 'image' | 'video' | null;
    location: string | null;
    start_time: Date;
    end_time: Date;
    created_at: Date | null;
    organizer_id: string;
    users: { full_name: string };
    event_stickers: { label: string; target_url: string | null }[];
    _count: { event_likes: number; event_comments: number };
  }) {
    return {
      id: post.event_id,
      title: post.title,
      description: post.description,
      mediaUrl: post.media_url,
      mediaType: post.media_type,
      location: post.location,
      startTime: post.start_time,
      endTime: post.end_time,
      createdAt: post.created_at,
      organizerId: post.organizer_id,
      organizerName: post.users.full_name,
      registration: post.event_stickers[0]
        ? {
            label: post.event_stickers[0].label,
            targetUrl: post.event_stickers[0].target_url,
          }
        : null,
      likeCount: post._count.event_likes,
      commentCount: post._count.event_comments,
    };
  }
}
