import '../../standards/rule.dart';
import '../../standards/standards.dart';
import '../prop.dart';

/// How things move.
abstract final class MotionProps {
  static const scale = NumberProp(
    'motion.scale',
    group: PropGroup.motion,
    rule: Standards.motionScale,
    standard: 1,
    en: 'Length of all movement',
    fa: 'مدت همه‌ی حرکت‌ها',
  );
  static final curve = ChoiceProp<MotionCurve>(
    'motion.curve',
    group: PropGroup.motion,
    values: MotionCurve.values,
    standard: MotionCurve.gentle,
    why: 'Movement that slows down at its end is followed by the eye.',
    source: StandardSource.motionLength,
    en: 'Kind of movement',
    fa: 'نوع حرکت',
    names: const {
      MotionCurve.standard: ('Lively', 'سرزنده'),
      MotionCurve.gentle: ('Gentle', 'آرام'),
      MotionCurve.crisp: ('Quick start', 'شروع سریع'),
      MotionCurve.linear: ('Even', 'یکنواخت'),
    },
  );
  static final all = <Prop<Object?>>[scale, curve];
}
