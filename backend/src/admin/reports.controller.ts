import { Body, Controller, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { IsOptional, IsString, IsUUID, MaxLength, MinLength } from 'class-validator';
import { JwtAuthGuard } from '../auth/jwt-auth.guard.js';
import { CurrentUser } from '../auth/current-user.decorator.js';
import type { AuthenticatedUser } from '../common/interfaces/authenticated-user.interface.js';
import { AdminService } from './admin.service.js';

class CreateReportDto {
  @IsString() @MaxLength(36) @IsOptional() eventId?: string;
  @IsUUID() @IsOptional() commentId?: string;
  @IsString() @MinLength(3) @MaxLength(500) reason!: string;
}

@ApiTags('Reports')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('reports')
export class ReportsController {
  constructor(private readonly service: AdminService) {}
  @Post()
  create(@CurrentUser() user: AuthenticatedUser, @Body() dto: CreateReportDto) {
    return this.service.createReport(user.userId, dto.eventId, dto.reason, dto.commentId);
  }
}