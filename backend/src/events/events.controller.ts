import {
  Body,
  Controller,
  Delete,
  Get,
  Headers,
  Param,
  Patch,
  Post,
  Query,
  UseGuards,
  UploadedFile,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { ApiBody, ApiConsumes, ApiQuery, ApiTags } from '@nestjs/swagger';
import { JwtService } from '@nestjs/jwt';
import { CreateEventDto } from './dto/create-event.dto.js';
import { UpdateEventDto } from './dto/update-event.dto.js';
import { EventsService } from './events.service.js';
import { JwtAuthGuard } from '../auth/jwt-auth.guard.js';
import { OptionalJwtAuthGuard } from '../auth/optional-jwt-auth.guard.js';
import { CurrentUser } from '../auth/current-user.decorator.js';
import type { AuthenticatedUser } from '../common/interfaces/authenticated-user.interface.js';
import 'multer';

@ApiTags('Events')
@Controller('events')
export class EventsController {
  constructor(
    private readonly eventsService: EventsService,
    private readonly jwtService: JwtService,
  ) {}

  @Get()
  @UseGuards(OptionalJwtAuthGuard)
  list(@CurrentUser() user?: AuthenticatedUser) {
    return this.eventsService.list(user?.userId);
  }

  // SS-94, SS-95, SS-97: Vertical scrolling feed (approved only, paginated, skips seen posts for logged-in users)
  @Get('feed')
  @ApiQuery({ name: 'limit', required: false, example: 10 })
  @ApiQuery({ name: 'cursor', required: false })
  async feed(
    @Query('limit') limit?: string,
    @Query('cursor') cursor?: string,
    @Headers('authorization') authHeader?: string,
  ) {
    let userId: string | undefined;
    if (authHeader?.startsWith('Bearer ')) {
      try {
        const payload = await this.jwtService.verifyAsync<{ sub?: string }>(
          authHeader.slice(7),
        );
        userId = payload.sub;
      } catch {
        // Ignore invalid/expired token and serve guest feed
      }
    }

    const parsedLimit = limit ? Number.parseInt(limit, 10) : 10;
    return this.eventsService.getFeed({
      userId,
      limit: Number.isNaN(parsedLimit) ? 10 : parsedLimit,
      cursor,
    });
  }

  @Get(':eventId')
  get(@Param('eventId') eventId: string) {
    return this.eventsService.get(eventId);
  }

  @Post(':eventId/view')
  @UseGuards(JwtAuthGuard)
  markViewed(
    @Param('eventId') eventId: string,
    @CurrentUser() user: AuthenticatedUser,
  ) {
    return this.eventsService.markViewed(eventId, user.userId);
  }

  @Post('upload')
  @ApiConsumes('multipart/form-data')
  @ApiBody({
    schema: {
      type: 'object',
      properties: { file: { type: 'string', format: 'binary' } },
    },
  })
  @UseInterceptors(
    FileInterceptor('file', {
      limits: { fileSize: 25 * 1024 * 1024 },
    }),
  )
  uploadMedia(@UploadedFile() file: Express.Multer.File) {
    return this.eventsService.uploadMedia(file);
  }

  @Post()
  @UseGuards(JwtAuthGuard)
  createEvent(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: CreateEventDto,
  ) {
    return this.eventsService.createEvent(user.userId, dto);
  }

  @Patch(':eventId')
  @UseGuards(JwtAuthGuard)
  updateEvent(
    @Param('eventId') eventId: string,
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: UpdateEventDto,
  ) {
    return this.eventsService.updateEvent(eventId, user.userId, dto);
  }

  @Delete(':eventId')
  @UseGuards(JwtAuthGuard)
  deleteEvent(
    @Param('eventId') eventId: string,
    @CurrentUser() user: AuthenticatedUser,
  ) {
    return this.eventsService.deleteEvent(eventId, user.userId);
  }
}