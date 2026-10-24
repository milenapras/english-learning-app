
import { Module } from '@nestjs/common';
import { StudyWordsController } from './study-words.controller';
import { StudyWordsService } from './study-words.service';
import { AuthModule } from '../auth/auth.module';

@Module({
  imports: [AuthModule],
  controllers: [StudyWordsController],
  providers: [StudyWordsService],
})
export class StudyWordsModule {}
