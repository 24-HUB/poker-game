import type { Page } from '@playwright/test';

export function observeRevocation(page: Page, options: {
  alias: 'C' | 'D';
  mode: 'fixture' | 'hosted';
  onReady: (reset: Page) => void | Promise<void>;
}): Promise<string>;
