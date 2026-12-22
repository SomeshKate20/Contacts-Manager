import '../entities/contact.dart';
import '../repositories/contact_repository.dart';

class CreateContactUseCase {
  const CreateContactUseCase(this._repository);

  final ContactRepository _repository;

  Future<String> call(ContactDraft draft) => _repository.createContact(draft);
}
