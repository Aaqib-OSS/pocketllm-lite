import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/features/model_browser/presentation/model_store_screen.dart';

void main() {
  test('a stopped download shows the reason without the Exception prefix', () {
    expect(
      downloadErrorText(Exception('This model is gated.')),
      'This model is gated.',
    );
    expect(downloadErrorText(StateError('Disk full')), 'Bad state: Disk full');
  });
}
