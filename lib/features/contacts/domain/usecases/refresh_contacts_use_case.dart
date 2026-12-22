import '../repositories/contact_repository.dart';

class RefreshContactsUseCase {
  const RefreshContactsUseCase(this._repository);

  final ContactRepository _repository;

  Future<bool> call({required int limit, required int skip}) =>
      _repository.refreshPage(limit: limit, skip: skip);
}
