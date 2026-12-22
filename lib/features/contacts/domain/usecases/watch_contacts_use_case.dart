import '../entities/contact.dart';
import '../repositories/contact_repository.dart';

class WatchContactsUseCase {
  const WatchContactsUseCase(this._repository);

  final ContactRepository _repository;

  Stream<List<Contact>> call() => _repository.watchContacts();
}
