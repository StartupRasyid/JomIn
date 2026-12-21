import { describe, expect, it, vi } from 'vitest';
import { BadRequestException, ConflictException, ForbiddenException } from '@nestjs/common';
import { OrganizationApplicationsService } from './organization-applications.service.js';

vi.mock('@supabase/supabase-js', () => ({ createClient: () => ({ storage: {} }) }));

const dto = {
  organiserName: 'Computing Society',
  organisationType: 'Student club or society',
  description: 'We organise regular workshops for students.',
  affiliation: 'University Computing Faculty',
  representativeRole: 'Society president',
  contactEmail: 'society@example.com',
  proofUrl: 'https://example.com/society',
  declaration: 'true',
};

function setup(role = 'student', existing: unknown = null) {
  const tx = {
    organization_applications: {
      create: vi.fn().mockResolvedValue({}),
      updateMany: vi.fn().mockResolvedValue({ count: 1 }),
    },
    users: { update: vi.fn().mockResolvedValue({}) },
  };
  const prisma = {
    users: { findUnique: vi.fn().mockResolvedValue({ role, is_banned: false, is_verified: true }) },
    organization_applications: {
      findUnique: vi.fn().mockResolvedValue(existing),
    },
    $transaction: vi.fn(async (fn: (arg: typeof tx) => unknown) => fn(tx)),
  };
  const service = new OrganizationApplicationsService(prisma as never, { getOrThrow: () => 'test' } as never);
  return { service, tx, prisma };
}

describe('organisation applications', () => {
  it('submits a student application without promoting the account', async () => {
    const { service, tx } = setup();
    await service.submit('student-id', dto);
    expect(tx.organization_applications.create).toHaveBeenCalledWith({
      data: expect.objectContaining({ user_id: 'student-id', status: 'pending' }),
    });
    expect(tx.users.update).toHaveBeenCalledWith({
      where: { user_id: 'student-id' },
      data: { organization_review_status: 'pending', organization_review_reason: null },
    });
  });

  it('requires proof and a declaration', async () => {
    const { service } = setup();
    await expect(service.submit('student-id', { ...dto, proofUrl: '' })).rejects.toBeInstanceOf(BadRequestException);
    await expect(service.submit('student-id', { ...dto, declaration: 'false' })).rejects.toBeInstanceOf(BadRequestException);
  });

  it('prevents duplicate submissions and non-student applications', async () => {
    await expect(setup('student', { status: 'pending' }).service.submit('student-id', dto))
      .rejects.toBeInstanceOf(ConflictException);
    await expect(setup('admin').service.submit('admin-id', dto)).rejects.toBeInstanceOf(ForbiddenException);
  });

  it('allows requested changes to be resubmitted', async () => {
    const { service, tx } = setup('student', { status: 'changes_requested', proof_path: null });
    await service.submit('student-id', dto);
    expect(tx.organization_applications.updateMany).toHaveBeenCalled();
  });
});
