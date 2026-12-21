import { Body, Controller, Delete, Get, Param, Patch, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { IsIn, IsString, MaxLength, MinLength } from 'class-validator';
import { CurrentUser } from '../auth/current-user.decorator.js';
import type { AuthenticatedUser } from '../common/interfaces/authenticated-user.interface.js';
import { JwtAuthGuard } from '../auth/jwt-auth.guard.js';
import { AdminService } from './admin.service.js';
import { AdminOnlyGuard } from './admin-only.guard.js';
import { OrganizationApplicationsService } from '../profile/organization-applications.service.js';

class WarningDto {
  @IsString() @MinLength(3) @MaxLength(500) reason!: string;
}
class ReasonDto {
  @IsString() @MinLength(3) @MaxLength(500) reason!: string;
}
class OrganizationReviewDto extends ReasonDto {
  @IsIn(['rejected', 'changes_requested', 'information_requested'])
  status!: 'rejected' | 'changes_requested' | 'information_requested';
}
class ReportStatusDto {
  @IsIn(['resolved', 'dismissed']) status!: 'resolved' | 'dismissed';
}

@ApiTags('Admin')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard, AdminOnlyGuard)
@Controller('admin')
export class AdminController {
  constructor(private readonly service: AdminService, private readonly applications: OrganizationApplicationsService) {}
  @Get('overview') overview() { return this.service.overview(); }
  @Get('organizations') organizations() { return this.service.organizations(); }
  @Get('organizations/:id/proof') organizationProof(@Param('id') id: string) { return this.applications.proofUrl(id); }
  @Patch('organizations/:id/approve') approve(@Param('id') id: string) { return this.service.reviewOrganization(id, 'approved'); }
  @Patch('organizations/:id/review') reviewOrganization(@Param('id') id: string, @Body() dto: OrganizationReviewDto) { return this.service.reviewOrganization(id, dto.status, dto.reason); }
  @Patch('organizations/:id/suspend') suspend(@Param('id') id: string, @Body() dto: ReasonDto) { return this.service.suspendOrganization(id, dto.reason); }
  @Patch('organizations/:id/revoke-suspension') revoke(@Param('id') id: string) { return this.service.revokeOrganizationSuspension(id); }
  @Post('organizations/:id/warnings') warnOrganization(@Param('id') id: string, @Body() dto: WarningDto, @CurrentUser() user: AuthenticatedUser) { return this.service.warn(id, user.userId, dto.reason, true); }
  @Get('reports') reports() { return this.service.reports(); }
  @Patch('reports/:id') reviewReport(@Param('id') id: string, @Body() dto: ReportStatusDto, @CurrentUser() user: AuthenticatedUser) { return this.service.reviewReport(id, dto.status, user.userId); }
  @Get('posts') posts() { return this.service.posts(); }
  @Patch('posts/:id/approve')
  approvePost(@Param('id') id: string, @CurrentUser() user: AuthenticatedUser) {
    return this.service.approvePost(id, user.userId);
  }

  @Patch('posts/:id/reject')
  rejectPost(
    @Param('id') id: string,
    @Body() dto: ReasonDto,
    @CurrentUser() user: AuthenticatedUser,
  ) {
    return this.service.rejectPost(id, dto.reason, user.userId);
  }
  @Delete('posts/:id') deletePost(@Param('id') id: string) { return this.service.deletePost(id); }
  @Get('users') users() { return this.service.users(); }
  @Patch('users/:id/ban') ban(@Param('id') id: string, @Body() dto: ReasonDto) { return this.service.ban(id, true, dto.reason); }
  @Patch('users/:id/unban') unban(@Param('id') id: string) { return this.service.ban(id, false); }
  @Post('users/:id/warnings') warnUser(@Param('id') id: string, @Body() dto: WarningDto, @CurrentUser() user: AuthenticatedUser) { return this.service.warn(id, user.userId, dto.reason, false); }
}
