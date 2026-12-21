import { IsIn, IsOptional, IsString, MaxLength, MinLength } from 'class-validator';

export const ORGANISATION_TYPES = [
  'Student club or society', 'University department', 'Student council',
  'Community group', 'Company or nonprofit', 'Other',
] as const;

export class OrganizationApplicationDto {
  @IsString() @MinLength(2) @MaxLength(150)
  organiserName!: string;

  @IsIn(ORGANISATION_TYPES)
  organisationType!: string;

  @IsString() @MinLength(20) @MaxLength(2000)
  description!: string;

  @IsString() @MinLength(2) @MaxLength(150)
  affiliation!: string;

  @IsString() @MinLength(2) @MaxLength(100)
  representativeRole!: string;

  @IsString() @MaxLength(255)
  contactEmail!: string;

  @IsOptional() @IsString() @MaxLength(2000)
  proofUrl?: string;

  @IsString()
  declaration!: string;
}
