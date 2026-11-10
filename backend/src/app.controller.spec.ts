
import { AppController } from './app.controller';

describe('AppController', () => {
  let appController: AppController;

  beforeEach(() => {
    appController = new AppController();
  });

  describe('health', () => {
    it('should return API health status', () => {
      expect(appController.getHealth()).toEqual({
        status: 'ok',
        message: 'English Learning API is running',
      });
    });
  });
});

