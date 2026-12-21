import { ApiPropertyOptional } from '@nestjs/swagger';
import {
  IsInt,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
} from 'class-validator';

export class UpdateProfileDto {
  @ApiPropertyOptional({ example: 'Aina Sofea' })
  @IsOptional()
  @IsString()
  @MaxLength(100)
  fullName?: string;

  @ApiPropertyOptional({ example: 'Degree • Faculty of Computing (FC)' })
  @IsOptional()
  @IsString()
  @MaxLength(100)
  faculty?: string;

  @ApiPropertyOptional({ example: 3 })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(8)
  yearOfStudy?: number | null;

  @ApiPropertyOptional({ example: 'Year 3 CS student interested in AI and hackathons.' })
  @IsOptional()
  @IsString()
  @MaxLength(500)
  bio?: string;
}