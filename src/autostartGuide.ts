import { showDialog } from './components/Dialog';
import { openAutostartSettings } from './native';

/** Opens the phone's own autostart / app-launch screen directly. Only if the brand has none we know of, show a short hint. */
export function showAutostartGuide() {
  const opened = openAutostartSettings();
  if (opened) return;
  showDialog({
    title: 'التشغيل التلقائي',
    icon: 'info',
    body: 'فتحنا صفحة التطبيق. ادخل على «البطارية» أو «تشغيل التطبيق» وفعّل التشغيل التلقائي والتشغيل في الخلفية لبصيرة.',
  });
}
