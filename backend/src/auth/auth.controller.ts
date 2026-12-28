
import {
  Body,
  Controller,
  Post,
  Get,
  HttpCode,
  Headers,
  UseGuards,
} from '@nestjs/common';

import { ApiTags, ApiBearerAuth } from '@nestjs/swagger';
import { Throttle } from '@nestjs/throttler';

import { AuthService } from './auth.service.js';
import { RegisterDto } from './dto/register.dto.js';
import { LoginDto } from './dto/login.dto.js';
import { VerifyEmailDto } from './dto/verify-email.dto.js';
import { ResendVerificationDto } from './dto/resend-verification.dto.js';
import { ForgotPasswordDto } from './dto/forgot-password.dto.js';
import { ResetPasswordDto } from './dto/reset-password.dto.js';
import { BanAppealDto } from './dto/ban-appeal.dto.js';

import { JwtAuthGuard } from './jwt-auth.guard.js';
import { CurrentUser } from './current-user.decorator.js';
import type { AuthenticatedUser } from '../common/interfaces/authenticated-user.interface.js';

@ApiTags('auth')
@Controller('auth')
export class AuthController {
  constructor(private readonly authService: AuthService) {}

  // Register a new account
  @Post('register')
  register(@Body() dto: RegisterDto, @Headers('origin') origin?: string) {
    return this.authService.register(dto, origin);
  }

  // Verify email address
  @Post('verify-email')
  verifyEmail(@Body() dto: VerifyEmailDto) {
    return this.authService.verifyEmail(dto.token);
  }

  // Resend verification email
  @Post('resend-verification')
  @Throttle({ default: { limit: 3, ttl: 60000 } })
  resendVerification(
    @Body() dto: ResendVerificationDto,
    @Headers('origin') origin?: string,
  ) {
    return this.authService.resendVerificationEmail(dto.email, origin);
  }

    // Request a password reset email
  @Post('forgot-password')
  @HttpCode(200)
  @Throttle({ default: { limit: 3, ttl: 60000 } })
  forgotPassword(
    @Body() dto: ForgotPasswordDto,
    @Headers('origin') origin?: string,
  ) {
    return this.authService.forgotPassword(dto.email, origin);
  }

  // Set a new password using the emailed token
  @Post('reset-password')
  @HttpCode(200)
  @Throttle({ default: { limit: 5, ttl: 60000 } })
  resetPassword(@Body() dto: ResetPasswordDto) {
    return this.authService.resetPassword(dto.token, dto.newPassword);
  }

  // Login
  @Post('login')
  @HttpCode(200)
  login(@Body() dto: LoginDto) {
    return this.authService.login(dto);
  }

  // Submit an appeal for a banned account.
  @Post('ban-appeal')
  @HttpCode(201)
  @Throttle({ default: { limit: 3, ttl: 60000 } })
  submitBanAppeal(@Body() dto: BanAppealDto) {
    return this.authService.submitBanAppeal(dto);
  }

  // Get current authenticated user
  @Get('me')
  @UseGuards(JwtAuthGuard)
  @ApiBearerAuth()
  me(@CurrentUser() user: AuthenticatedUser) {
    return this.authService.getMe(user.userId);
  }
}
