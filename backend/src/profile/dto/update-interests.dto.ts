import { ApiProperty } from '@nestjs/swagger';
import { ArrayMinSize, IsArray, IsUUID } from 'class-validator';

export class UpdateInterestsDto {
  @ApiProperty({
    type: [String],
    example: ['11111111-1111-4111-8111-111111111111'],
  })
  @IsArray()
  @ArrayMinSize(1, { message: 'Select at least one interest.' })
  @IsUUID('4', { each: true })
  interestIds!: string[];
}