import { ApiProperty } from '@nestjs/swagger';
import { IsEmail, MaxLength } from 'class-validator';

export class ForgotPasswordDto {
  @ApiProperty({ example: 'aina@graduate.utm.my' })
  @IsEmail()
  @MaxLength(255)
  email!: string;
}