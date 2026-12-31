import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:pocketllm_lite/core/constants/app_constants.dart';
import 'package:pocketllm_lite/services/ollama_service.dart';

class MockClient extends http.BaseClient {
  final requested = <Uri>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requested.add(request.url);
    return http.StreamedResponse(const Stream.empty(), 200);
  }
}

void main() {
  group('OllamaService address', () {
    test('a base URL that is not http or https is refused', () {
      for (final url in [
        'ftp://example.com',
        'file:///etc/passwd',
        'javascript:alert(1)',
        'not a url',
      ]) {
        expect(() => OllamaService(baseUrl: url), throwsArgumentError);
      }
      for (final url in ['http://localhost:11434', 'https://example.com']) {
        expect(OllamaService(baseUrl: url).baseUrl, url);
      }
    });

    test('a saved address counts at once, an invalid one never', () async {
      String? saved;
      final client = MockClient();
      final service = OllamaService(
        client: client,
        savedBaseUrl: () => saved,
      );
      expect(service.baseUrl, AppConstants.defaultOllamaBaseUrl);

      saved = 'http://127.0.0.1:11999';
      expect(await service.checkConnection(), isTrue);
      expect(client.requested.single.toString(), '$saved/api/tags');

      for (final url in [
        'ftp://example.com',
        'file:///etc/passwd',
        'javascript:alert(1)',
        'not a url',
      ]) {
        saved = url;
        expect(service.baseUrl, AppConstants.defaultOllamaBaseUrl);
      }
    });
  });
}
