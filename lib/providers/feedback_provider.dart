import 'package:flutter/material.dart';

import '../core/network/api_result.dart';
import '../core/network/paged_list.dart';
import '../models/feedback_model.dart';
import '../services/feedback_services.dart';

class FeedbackProvider extends ChangeNotifier {
  FeedbackProvider() {
    inbox = PagedList((page) => _service.fetchOwnerFeedback(page: page), notify: notifyListeners);
  }

  final FeedbackService _service = FeedbackService();

  /// Messages received on the owner's properties.
  late final PagedList<FeedbackModel> inbox;

  Future<void> loadInbox() => inbox.refresh();

  Future<ApiResult> send({required String propertyUuid, required String message}) =>
      _service.sendFeedback(propertyUuid, message);

  Future<PageResult<FeedbackModel>> forProperty(String propertyUuid, {int page = 1}) =>
      _service.fetchForProperty(propertyUuid, page: page);

  void clear() {
    inbox.reset();
    notifyListeners();
  }
}
