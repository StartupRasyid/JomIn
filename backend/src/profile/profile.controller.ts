import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Put,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import {
  ApiBearerAuth,
  ApiBody,
  ApiConsumes,
  ApiTags,
} from '@nestjs/swagger';
import { CurrentUser } from '../auth/current-user.decorator.js';
import { JwtAuthGuard } from '../auth/jwt-auth.guard.js';
import type { AuthenticatedUser } from '../common/interfaces/authenticated-user.interface.js';
import { UpdateProfileDto } from './dto/update-profile.dto.js';
import { UpdateInterestsDto } from './dto/update-interests.dto.js';
import { ProfileService } from './profile.service.js';
import 'multer';

@ApiTags('Profile')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('profile')
export class ProfileController {
  constructor(private readonly profileService: ProfileService) {}

  @Get('me')
  getMyProfile(@CurrentUser() user: AuthenticatedUser) {
    return this.profileService.getMyProfile(user.userId);
  }

  @Patch('me')
  updateMyProfile(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: UpdateProfileDto,
  ) {
    return this.profileService.updateMyProfile(user.userId, dto);
  }

  @Patch('me/interests')
  updateMyInterests(
    @CurrentUser() user: AuthenticatedUser,
    @Body() dto: UpdateInterestsDto,
  ) {
    return this.profileService.updateMyInterests(user.userId, dto);
  }
  
  @Post('me/avatar')
  @ApiConsumes('multipart/form-data')
  @ApiBody({
    schema: {
      type: 'object',
      properties: { file: { type: 'string', format: 'binary' } },
    },
  })
  @UseInterceptors(
    FileInterceptor('file', { limits: { fileSize: 5 * 1024 * 1024 } }), // 5 MB
  )
  uploadAvatar(
    @CurrentUser() user: AuthenticatedUser,
    @UploadedFile() file: Express.Multer.File,
  ) {
    return this.profileService.uploadAvatar(user.userId, file);
  }

  // Keep this below the 'me' routes so 'me' is never read as an id.
  @Get(':userId')
  getUserProfile(@Param('userId', new ParseUUIDPipe()) userId: string) {
    return this.profileService.getPublicProfile(userId);
  }
  
  @Get('me/saved')
  getMySaved(@CurrentUser() user: AuthenticatedUser) {
    return this.profileService.getSavedEvents(user.userId);
  }

  @Put('me/saved/:eventId')
  saveEvent(
    @CurrentUser() user: AuthenticatedUser,
    @Param('eventId', new ParseUUIDPipe()) eventId: string,
  ) {
    return this.profileService.saveEvent(user.userId, eventId);
  }

  @Delete('me/saved/:eventId')
  unsaveEvent(
    @CurrentUser() user: AuthenticatedUser,
    @Param('eventId', new ParseUUIDPipe()) eventId: string,
  ) {
    return this.profileService.unsaveEvent(user.userId, eventId);
  }

  @Post('me/banner')
  @ApiConsumes('multipart/form-data')
  @ApiBody({
    schema: {
      type: 'object',
      properties: { file: { type: 'string', format: 'binary' } },
    },
  })
  @UseInterceptors(
    FileInterceptor('file', { limits: { fileSize: 8 * 1024 * 1024 } }), // 8 MB
  )
  uploadBanner(
    @CurrentUser() user: AuthenticatedUser,
    @UploadedFile() file: Express.Multer.File,
  ) {
    return this.profileService.uploadBanner(user.userId, file);
  }

  @Delete('me/banner')
  removeBanner(@CurrentUser() user: AuthenticatedUser) {
    return this.profileService.removeBanner(user.userId);
  }
}