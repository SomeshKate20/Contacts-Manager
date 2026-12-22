import '../repositories/contact_repository.dart';

class SearchContactsUseCase {
  const SearchContactsUseCase(this._repository);

  final ContactRepository _repository;

  Future<void> call(String query) => _repository.searchContacts(query);
}
