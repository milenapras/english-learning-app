
import {
    IsArray,
    IsEnum,
    IsOptional,
    IsString,
    MaxLength,
    MinLength,
    ArrayMinSize,
    ValidateNested,
  } from 'class-validator';
  import { Type } from 'class-transformer';
  import { EnglishLevel, PartOfSpeech } from '../../generated/prisma/enums';

  class CreateWordExampleDto {
    @IsString()
    @MinLength(1)
    @MaxLength(500)
    sentenceEn: string;

    @IsOptional()
    @IsString()
    @MaxLength(500)
    sentenceRu?: string;
  }

  export class CreateWordDto {
    @IsString()
    @MinLength(1)
    @MaxLength(100)
    english: string;

    @IsEnum(PartOfSpeech)
    partOfSpeech: PartOfSpeech;

    @IsOptional()
    @IsEnum(EnglishLevel)
    cefrLevel?: EnglishLevel;

    @IsOptional()
    @IsString()
    @MaxLength(100)
    pronunciation?: string;

    @IsOptional()
    @IsString()
    @MaxLength(1000)
    definition?: string;

    @IsOptional()
    @IsString()
    @MaxLength(1000)
    audioUrl?: string;

    @IsOptional()
    @IsString()
    @MaxLength(1000)
    imageUrl?: string;

    @IsArray()
    @ArrayMinSize(1)
    translations: string[];

    @IsOptional()
    @IsArray()
    @ValidateNested({ each: true })
    @Type(() => CreateWordExampleDto)
    examples?: CreateWordExampleDto[];
  }
