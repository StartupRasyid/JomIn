import { Module } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtModule } from '@nestjs/jwt';
import { AuthController } from './auth.controller.js';
import { AuthService } from './auth.service.js';
import { EmailService } from './email.service.js';
import { VerificationTokenCleanupService } from './verification-token-cleanup.service.js';
import { JwtAuthGuard } from './jwt-auth.guard.js';

@Module({
  imports: [
    JwtModule.registerAsync({
      inject: [ConfigService],
      useFactory: (config: ConfigService) => ({
        secret: config.getOrThrow<string>('JWT_SECRET'),
        signOptions: { expiresIn: 60 * 60 * 24 * 7 }, // 7 days, in seconds
      }),
    }),
  ],
  controllers: [AuthController],
  providers: [AuthService, EmailService, VerificationTokenCleanupService, JwtAuthGuard],
  exports: [JwtModule, JwtAuthGuard, EmailService],
})
export class AuthModule {}