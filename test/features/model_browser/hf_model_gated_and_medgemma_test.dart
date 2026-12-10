import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketllm_lite/features/model_browser/domain/hf_model.dart';
import 'package:pocketllm_lite/features/model_browser/providers/model_browser_provider.dart';
import 'package:pocketllm_lite/services/huggingface_service.dart';
import 'package:pocketllm_lite/services/network_gateway.dart';
import 'package:pocketllm_lite/services/network_policy_service.dart';

Map<String, dynamic> _baseModelJson({Object? gated}) => <String, dynamic>{
      'id': 'litert-community/medgemma-2-e4b-it-litert-lm',
      'downloads': 10,
      'likes': 2,
      'tags': const ['litert-lm', 'medical', 'license:other'],
      'lastModified': '2026-12-08T00:00:00.000Z',
      if (gated != null) 'gated': gated,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HFModel gated parsing', () {
    test('treats auto, manual, true, and non-false strings as gated', () {
      for (final value in <Object>['auto', 'manual', 'true', true, 'custom']) {
        final model = HFModel.fromJson(_baseModelJson(gated: value));
        expect(model.isGated, isTrue, reason: 'gated=$value should be gated');
      }
    });

    test('treats false, null, "false", and empty string as not gated', () {
      expect(HFModel.fromJson(_baseModelJson()).isGated, isFalse);
      for (final value in <Object>[false, 'false', 'FALSE', '  ']) {
        final model = HFModel.fromJson(_baseModelJson(gated: value));
        expect(model.isGated, isFalse, reason: 'gated=$value should be open');
      }
    });
  });

  group('Curated LiteRT-LM MedGemma entry', () {
    test('includes MedGemma 2 E4B as gated medical LiteRT-LM model', () {
      final medGemma = curatedLiteRtLmHfModels.firstWhere(
        (m) => m.id == 'litert-community/medgemma-2-e4b-it-litert-lm',
      );
      expect(medGemma.author, 'litert-community');
      expect(medGemma.name, 'medgemma-2-e4b-it-litert-lm');
      expect(medGemma.isGated, isTrue);
      expect(medGemma.license, 'other');
      expect(medGemma.tags, containsAll(const ['litert-lm', 'medical']));
      expect(medGemma.lastModified, DateTime.utc(2026, 12, 8));
      expect(medGemma.isLiteRtLm, isTrue);
    });
  });

  group('HuggingFaceService gated access errors', () {
    test('getModelFiles and getModelDetails explain terms + token on 401/403',
        () async {
      FlutterSecureStorage.setMockInitialValues(const {});
      final mockClient = MockClient(
        (request) async => http.Response('Access to model is restricted', 401),
      );
      final service = HuggingFaceService(
        network: NetworkGateway(
          client: mockClient,
          policy: NetworkPolicyService.test(),
        ),
      );

      await expectLater(
        service.getModelFiles('litert-community/medgemma-2-e4b-it-litert-lm'),
        throwsA(
          predicate<Object>(
            (e) =>
                e.toString().contains('Accept') &&
                e.toString().contains('Hugging Face') &&
                e.toString().contains('token in Settings'),
          ),
        ),
      );

      await expectLater(
        service.getModelDetails('litert-community/medgemma-2-e4b-it-litert-lm'),
        throwsA(
          predicate<Object>(
            (e) =>
                e.toString().contains('Accept') &&
                e.toString().contains('Hugging Face') &&
                e.toString().contains('token in Settings'),
          ),
        ),
      );
    });
  });
}
