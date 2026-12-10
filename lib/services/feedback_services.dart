import '../config/backend_apis.dart';
import '../core/network/api_client.dart';
import '../core/network/api_result.dart';
import '../models/feedback_model.dart';

class FeedbackService {
  final ApiClient _api = ApiClient.instance;

  Future<ApiResult> sendFeedback(String propertyUuid, String message) =>
      _api.post(ApiConstants.propertyFeedback, body: {'property': propertyUuid, 'message': message.trim()});

  Future<PageResult<FeedbackModel>> fetchOwnerFeedback({int page = 1}) =>
      _api.page(ApiConstants.ownerFeedback, FeedbackModel.fromJson, page: page);

  Future<PageResult<FeedbackModel>> fetchForProperty(String propertyUuid, {int page = 1}) =>
      _api.page(ApiConstants.propertyFeedback, FeedbackModel.fromJson, page: page, query: {'property': propertyUuid});
}
