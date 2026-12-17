import { IsEmail, IsString, MaxLength, MinLength } from 'class-validator';

export class BanAppealDto {
  @IsEmail()
  email!: string;

  @IsString()
  @MinLength(8)
  @MaxLength(200)
  password!: string;

  @IsString()
  @MinLength(10)
  @MaxLength(2000)
  appeal!: string;
}
