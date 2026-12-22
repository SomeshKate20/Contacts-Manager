import '../entities/contact.dart';
import '../repositories/contact_repository.dart';

class WatchContactUseCase {
  const WatchContactUseCase(this._repository);

  final ContactRepository _repository;

  Stream<Contact?> call(String localId) => _repository.watchContact(localId);
}
