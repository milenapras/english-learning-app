import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { AppController } from './app.controller';
import { AppService } from './app.service';
import { PrismaModule } from './prisma/prisma.module';
import { AuthModule } from './auth/auth.module';
import { WordsModule } from './words/words.module';
import { StudyWordsModule } from './study-words/study-words.module';
import { StudySessionsModule } from './study-sessions/study-sessions.module';
import { CollectionsModule } from './collections/collections.module';

@Module({
  imports: [
    ConfigModule.forRoot({ isGlobal: true }), 
    PrismaModule, 
    AuthModule, 
    WordsModule, 
    StudyWordsModule, 
    StudySessionsModule,
    CollectionsModule
  ],
  controllers: [AppController],
  providers: [AppService],
})
export class AppModule {}
