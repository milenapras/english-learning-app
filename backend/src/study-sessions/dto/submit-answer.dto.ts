
import {
    IsInt,
    IsOptional,
    IsString,
    Matches,
    Max,
    Min,
  } from 'class-validator';
  import { Type } from 'class-transformer';
  
  export class SubmitAnswerDto {
    @IsString()
    @Matches(/^[1-9]\d*$/, {
      message: 'questionId должен быть положительным целым числом в виде строки',
    })
    questionId: string;
  
    @IsString()
    @Matches(/^[1-9]\d*$/, {
      message:
        'selectedOptionId должен быть положительным целым числом в виде строки',
    })
    selectedOptionId: string;
  
    @IsOptional()
    @Type(() => Number)
    @IsInt()
    @Min(0)
    @Max(3600000)
    responseTimeMs?: number;
  }
  