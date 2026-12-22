import '../repositories/contact_repository.dart';

class DeleteContactUseCase {
  const DeleteContactUseCase(this._repository);

  final ContactRepository _repository;

  Future<void> call(String localId) => _repository.deleteContact(localId);
}
