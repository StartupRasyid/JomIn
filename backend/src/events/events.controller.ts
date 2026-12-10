import {
  BadRequestException,
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Req,
  UploadedFile,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { ApiBody, ApiConsumes, ApiTags } from '@nestjs/swagger';
import { isUUID } from 'class-validator';
import { CreateEventDto } from './dto/create-event.dto.js';
import { UpdateEventDto } from './dto/update-event.dto.js';
import { EventsService } from './events.service.js';
import 'multer';

@ApiTags('Events')
@Controller('events')
export class EventsController {
  constructor(private readonly eventsService: EventsService) {}

  @Get()
  list() {
    return this.eventsService.list();
  }

  @Get(':eventId')
  get(@Param('eventId') eventId: string) {
    return this.eventsService.get(eventId);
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
  createEvent(@Req() req: any, @Body() dto: CreateEventDto) {
    const organizerId = this.extractOrganizerId(req);
    return this.eventsService.createEvent(organizerId, dto);
  }

  @Patch(':eventId')
  updateEvent(
    @Param('eventId') eventId: string,
    @Req() req: any,
    @Body() dto: UpdateEventDto,
  ) {
    const organizerId = this.extractOrganizerId(req);
    return this.eventsService.updateEvent(eventId, organizerId, dto);
  }

  @Delete(':eventId')
  deleteEvent(@Param('eventId') eventId: string, @Req() req: any) {
    const organizerId = this.extractOrganizerId(req);
    return this.eventsService.deleteEvent(eventId, organizerId);
  }

  private extractOrganizerId(req: any): string {
    const organizerId = req.user?.sub ?? req.headers['x-user-id'];
    if (!organizerId || !isUUID(organizerId)) {
      throw new BadRequestException('A valid organizer UUID is required.');
    }
    return organizerId;
  }
}