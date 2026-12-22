import '../entities/contact.dart';
import '../repositories/contact_repository.dart';

class UpdateContactUseCase {
  const UpdateContactUseCase(this._repository);

  final ContactRepository _repository;

  Future<void> call(String localId, ContactDraft draft) =>
      _repository.updateContact(localId, draft);
}
