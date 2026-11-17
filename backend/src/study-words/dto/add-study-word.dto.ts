
import { Type } from 'class-transformer';
import { IsInt, Min } from 'class-validator';

export class AddStudyWordDto {
  @Type(() => Number)
  @IsInt()
  @Min(1)
  meaningId: number;
}
