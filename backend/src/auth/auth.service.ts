
import {
  ConflictException,
  Injectable,
  ForbiddenException,
  Logger,
  UnauthorizedException,
} from '@nestjs/common';

import bcrypt from 'bcryptjs';
import { randomBytes, createHash } from 'node:crypto';
import { PrismaService } from '../prisma/prisma.service.js';
import { RegisterDto } from './dto/register.dto.js';
import { LoginDto } from './dto/login.dto.js';
import { BanAppealDto } from './dto/ban-appeal.dto.js';
import { JwtService } from '@nestjs/jwt';
import { EmailService } from './email.service.js';

@Injectable()
export class AuthService {
  private readonly logger = new Logger(AuthService.name);
  constructor(
    private readonly prisma: PrismaService,
    private readonly jwtService: JwtService,
    private readonly emailService: EmailService,
  ) {}

  // Generate a secure email verification token
  private generateVerificationToken() {
    const token = randomBytes(32).toString('hex');

    const tokenHash = createHash('sha256')
      .update(token)
      .digest('hex');

    return { token, tokenHash };
  }

  // Register a new user
  async register(dto: RegisterDto, frontendOrigin?: string) {
    const email = dto.email.trim().toLowerCase();
    

    const existing = await this.prisma.users.findUnique({
      where: { email },
    });

    // Avoid revealing whether an email is already registered
    if (existing) {
      return {
        message:
          'If registration is possible, please check your email for further instructions.',
      };
    }

    // Hash password
    const passwordHash = await bcrypt.hash(dto.password, 10);

    // Create user
    let user;

    const trimmedBio = dto.bio?.trim();

    try {
      user = await this.prisma.users.create({
        data: {
          email,
          password_hash: passwordHash,
          full_name: dto.fullName.trim(),
          faculty: dto.faculty?.trim() || null,
          year_of_study: dto.yearOfStudy ?? null,
          ...(trimmedBio
            ? {
                student_profiles: {
                  create: {
                    bio: trimmedBio,
                  },
                },
              }
            : {}),
        },
      });
    } catch (error) {
      // Handle duplicate email during simultaneous registrations
      if (
        typeof error === 'object' &&
        error !== null &&
        'code' in error &&
        error.code === 'P2002'
      ) {
        return {
          message:
            'If registration is possible, please check your email for further instructions.',
        };
      }

      throw error;
    }

    // Generate verification token
    const { token, tokenHash } = this.generateVerificationToken();

    // Token expires after 15 minutes
    const expiresAt = new Date(Date.now() + 15 * 60 * 1000);

    // Store hashed token in database
    await this.prisma.email_verification_tokens.create({
      data: {
        user_id: user.user_id,
        token_hash: tokenHash,
        expires_at: expiresAt,
      },
    });

    // Send verification email
    await this.emailService.sendVerificationEmail(email, token, frontendOrigin);

    return {
      message:
        'If registration is possible, please check your email for further instructions.',
    };
  }

  // Verify user's email address
  async verifyEmail(token: string) {
    const tokenHash = createHash('sha256')
      .update(token)
      .digest('hex');

    // Find matching verification token
    const verificationToken =
      await this.prisma.email_verification_tokens.findUnique({
        where: { token_hash: tokenHash },
      });

    if (!verificationToken) {
      throw new ConflictException(
        'Invalid or expired verification link.',
      );
    }

    // Check expiration
    if (verificationToken.expires_at <= new Date()) {
      await this.prisma.email_verification_tokens.delete({
        where: { token_id: verificationToken.token_id },
      });

      throw new ConflictException(
        'Verification link has expired. Please request a new one.',
      );
    }

    // Verify user and consume token
    await this.prisma.$transaction([
      this.prisma.users.update({
        where: { user_id: verificationToken.user_id },
        data: { is_verified: true },
      }),
      this.prisma.email_verification_tokens.delete({
        where: { token_id: verificationToken.token_id },
      }),
    ]);

    return {
      message: 'Email verified successfully. You can now log in.',
    };
  }

  // Resend email verification link
  async resendVerificationEmail(emailInput: string, frontendOrigin?: string) {
    const email = emailInput.trim().toLowerCase();

    const user = await this.prisma.users.findUnique({
      where: { email },
    });

    // Generic response for nonexistent accounts
    if (!user || user.is_verified) {
      return {
        message:
          'If the account is eligible, a verification email will be sent.',
      };
    }

    // Remove old verification tokens
    await this.prisma.email_verification_tokens.deleteMany({
      where: { user_id: user.user_id },
    });

    // Generate new token
    const { token, tokenHash } = this.generateVerificationToken();

    const expiresAt = new Date(Date.now() + 15 * 60 * 1000);

    // Store new token
    await this.prisma.email_verification_tokens.create({
      data: {
        user_id: user.user_id,
        token_hash: tokenHash,
        expires_at: expiresAt,
      },
    });

    // Send verification email
    await this.emailService.sendVerificationEmail(email, token, frontendOrigin);

    return {
      message:
        'If the account is eligible, a verification email will be sent.',
    };
  }

  // Start a password reset: email a one-time link.
  // Always returns the same message so it never reveals which emails are registered.
  async forgotPassword(emailInput: string, frontendOrigin?: string) {
    const email = emailInput.trim().toLowerCase();
    const genericResponse = {
      message:
        'If an account exists for that email, a password reset link has been sent.',
    };

    const user = await this.prisma.users.findUnique({ where: { email } });
    if (!user) return genericResponse;

    // Only one active reset link per user
    await this.prisma.password_reset_tokens.deleteMany({
      where: { user_id: user.user_id },
    });

    const { token, tokenHash } = this.generateVerificationToken();

    await this.prisma.password_reset_tokens.create({
      data: {
        user_id: user.user_id,
        token_hash: tokenHash,
        expires_at: new Date(Date.now() + 15 * 60 * 1000), // 15 minutes
      },
    });

    // Not awaited on purpose: response time must not reveal whether the account exists
    this.emailService
      .sendPasswordResetEmail(email, token, frontendOrigin)
      .catch((err) =>
        this.logger.error(
          `Failed to send password reset email: ${err instanceof Error ? err.message : err}`,
        ),
      );

    return genericResponse;
  }

  // Finish a password reset using the token from the email
  async resetPassword(token: string, newPassword: string) {
    const tokenHash = createHash('sha256').update(token).digest('hex');

    const resetToken = await this.prisma.password_reset_tokens.findUnique({
      where: { token_hash: tokenHash },
    });

    if (!resetToken) {
      throw new ConflictException('Invalid or expired password reset link.');
    }

    if (resetToken.expires_at <= new Date()) {
      await this.prisma.password_reset_tokens.delete({
        where: { token_id: resetToken.token_id },
      });
      throw new ConflictException(
        'Password reset link has expired. Please request a new one.',
      );
    }

    const passwordHash = await bcrypt.hash(newPassword, 10);

    await this.prisma.$transaction([
      this.prisma.users.update({
        where: { user_id: resetToken.user_id },
        data: { password_hash: passwordHash, updated_at: new Date() },
      }),
      // Burn this link and any other outstanding ones for the user
      this.prisma.password_reset_tokens.deleteMany({
        where: { user_id: resetToken.user_id },
      }),
    ]);

    return { message: 'Password updated successfully. You can now log in.' };
  }

  // Login
  async login(dto: LoginDto) {
    const email = dto.email.trim().toLowerCase();

    const user = await this.prisma.users.findUnique({
      where: { email },
    });

    const passwordOk = user
      ? await bcrypt.compare(dto.password, user.password_hash)
      : false;

    // Same error for nonexistent email and incorrect password
    if (!user || !passwordOk) {
      throw new UnauthorizedException('Invalid email or password.');
    }

    if (user.is_banned) {
      throw new ForbiddenException({
        code: 'ACCOUNT_BANNED',
        message: 'This account has been banned.',
        reason: user.ban_reason?.trim() || 'No reason was provided.',
      });
    }

    // Require email verification before login
    if (!user.is_verified) {
      throw new ForbiddenException(
        'Please verify your email before logging in.',
      );
    }

    // Generate JWT
    const accessToken = await this.jwtService.signAsync({
      sub: user.user_id,
      role: user.role,
    });

    return {
      accessToken,
      user: {
        id: user.user_id,
        email: user.email,
        fullName: user.full_name,
        role: user.role,
      },
    };
  }

  async submitBanAppeal(dto: BanAppealDto) {
    const email = dto.email.trim().toLowerCase();
    const user = await this.prisma.users.findUnique({ where: { email } });
    const passwordOk = user
      ? await bcrypt.compare(dto.password, user.password_hash)
      : false;

    if (!user || !passwordOk || !user.is_banned) {
      throw new UnauthorizedException('Unable to submit this appeal.');
    }

    await this.prisma.reports.create({
      data: {
        reporter_id: user.user_id,
        reason: `Ban appeal: ${dto.appeal.trim()}`,
      },
    });

    return { message: 'Your appeal has been submitted for review.' };
  }

  // Get current authenticated user
  async getMe(userId: string) {
    const user = await this.prisma.users.findUnique({
      where: { user_id: userId },
    });

    if (!user) {
      throw new UnauthorizedException('Account no longer exists.');
    }

    return {
      id: user.user_id,
      email: user.email,
      fullName: user.full_name,
      role: user.role,
      organizationApproved: user.organization_approved,
      organizationSuspended: user.organization_suspended,
      warningCount: user.warning_count,
      faculty: user.faculty,
      yearOfStudy: user.year_of_study,
      createdAt: user.created_at,
    };
  }
}
