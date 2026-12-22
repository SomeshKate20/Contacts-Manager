import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/contact.dart';
import '../providers/contact_providers.dart';

final contactFormProvider =
    NotifierProvider.family<ContactFormNotifier, ContactFormState, Contact?>(
      (initialContact) => ContactFormNotifier(initialContact),
    );

class ContactFormState {
  const ContactFormState({
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.avatar,
    required this.firstNameError,
    required this.emailError,
    required this.phoneError,
    required this.isSaving,
    required this.errorMessage,
  });

  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String? avatar;
  final String? firstNameError;
  final String? emailError;
  final String? phoneError;
  final bool isSaving;
  final String? errorMessage;

  ContactFormState copyWith({
    String? firstName,
    String? lastName,
    String? email,
    String? phone,
    Object? avatar = _unset,
    Object? firstNameError = _unset,
    Object? emailError = _unset,
    Object? phoneError = _unset,
    bool? isSaving,
    Object? errorMessage = _unset,
  }) {
    return ContactFormState(
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      avatar: avatar == _unset ? this.avatar : avatar as String?,
      firstNameError: firstNameError == _unset
          ? this.firstNameError
          : firstNameError as String?,
      emailError: emailError == _unset
          ? this.emailError
          : emailError as String?,
      phoneError: phoneError == _unset
          ? this.phoneError
          : phoneError as String?,
      isSaving: isSaving ?? this.isSaving,
      errorMessage: errorMessage == _unset
          ? this.errorMessage
          : errorMessage as String?,
    );
  }
}

class ContactFormNotifier extends Notifier<ContactFormState> {
  ContactFormNotifier(this._initialContact);

  final Contact? _initialContact;

  @override
  ContactFormState build() {
    return ContactFormState(
      firstName: _initialContact?.firstName ?? '',
      lastName: _initialContact?.lastName ?? '',
      email: _initialContact?.email ?? '',
      phone: _initialContact?.phone ?? '',
      avatar: _initialContact?.avatar,
      firstNameError: null,
      emailError: null,
      phoneError: null,
      isSaving: false,
      errorMessage: null,
    );
  }

  void updateFirstName(String value) {
    state = state.copyWith(
      firstName: value,
      firstNameError: null,
      errorMessage: null,
    );
  }

  void updateLastName(String value) {
    state = state.copyWith(lastName: value, errorMessage: null);
  }

  void updateEmail(String value) {
    state = state.copyWith(email: value, emailError: null, errorMessage: null);
  }

  void updatePhone(String value) {
    state = state.copyWith(phone: value, phoneError: null, errorMessage: null);
  }

  Future<bool> save() async {
    if (state.isSaving) {
      return false;
    }
    if (!_validate()) {
      return false;
    }

    state = state.copyWith(isSaving: true, errorMessage: null);
    final draft = ContactDraft(
      firstName: state.firstName.trim(),
      lastName: state.lastName.trim(),
      email: state.email.trim(),
      phone: state.phone.trim(),
      avatar: state.avatar,
    );

    try {
      if (_initialContact == null) {
        await ref.read(createContactUseCaseProvider)(draft);
      } else {
        await ref.read(updateContactUseCaseProvider)(
          _initialContact.localId,
          draft,
        );
      }
      return true;
    } on Object catch (error) {
      state = state.copyWith(isSaving: false, errorMessage: error.toString());
      return false;
    }
  }

  bool _validate() {
    final firstName = state.firstName.trim();
    final email = state.email.trim();
    final phone = state.phone.trim();
    final emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

    state = state.copyWith(
      firstNameError: firstName.isEmpty ? 'Name is required' : null,
      emailError: email.isEmpty
          ? 'Email is required'
          : emailPattern.hasMatch(email)
          ? null
          : 'Enter a valid email',
      phoneError: phone.isEmpty ? 'Phone is required' : null,
      errorMessage: null,
    );
    return state.firstNameError == null &&
        state.emailError == null &&
        state.phoneError == null;
  }
}

const _unset = Object();
