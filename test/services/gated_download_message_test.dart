import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketllm_lite/services/model_download_service.dart';

void main() {
  const url = 'https://huggingface.co/litert-community/'
      'medgemma-2-e4b-it-litert-lm/resolve/main/medgemma-2-e4b-it.litertlm';

  test('a 401 from the background worker explains the gated terms', () {
    final message = ModelDownloadService.gatedDownloadMessage(
      StateError('Server returned HTTP 401'),
      url,
      hasToken: false,
    );
    expect(message, contains('gated'));
    expect(message, contains('litert-community/medgemma-2-e4b-it-litert-lm'));
    expect(message, contains('token'));
  });

  test('a 403 with a token asks to accept terms and check the token', () {
    final error = DioException(
      requestOptions: RequestOptions(path: url),
      response:
          Response(requestOptions: RequestOptions(path: url), statusCode: 403),
    );
    final message =
        ModelDownloadService.gatedDownloadMessage(error, url, hasToken: true);
    expect(message, contains('check your Hugging Face token'));
  });

  test('other failures and other hosts are left alone', () {
    expect(
      ModelDownloadService.gatedDownloadMessage(
          StateError('Server returned HTTP 500'), url,
          hasToken: false),
      isNull,
    );
    expect(
      ModelDownloadService.gatedDownloadMessage(
        StateError('Server returned HTTP 401'),
        'https://example.com/a/b/model.gguf',
        hasToken: false,
      ),
      isNull,
    );
  });
}
