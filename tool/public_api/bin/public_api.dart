// Lists the public API of every package under `packages/`: each name its
// public libraries export, with modifiers, signatures and defaults.
//
//     dart run tool/public_api/bin/public_api.dart            # compare
//     dart run tool/public_api/bin/public_api.dart --update   # rewrite
//
// It also checks that no companion switches over an enum of the core that may
// grow without a default case: a companion on pub.dev would stop compiling the
// day a newer core adds a value.
//
// The lists are in `tool/public_api/snapshots/`. Run `flutter pub get` in the
// repository first: the packages are read through its package config.

import 'dart:io';

import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/type.dart';
import 'package:path/path.dart' as p;

Future<void> main(List<String> arguments) async {
  final update = arguments.contains('--update');
  final tool = p.dirname(p.dirname(p.fromUri(Platform.script)));
  final root = p.dirname(p.dirname(tool));
  final snapshots = Directory(p.join(tool, 'snapshots'))
    ..createSync(recursive: true);

  final packages =
      Directory(p.join(root, 'packages'))
          .listSync()
          .whereType<Directory>()
          .map((directory) => p.normalize(directory.path))
          .toList()
        ..sort();

  final contexts = AnalysisContextCollection(
    includedPaths: [for (final package in packages) p.join(package, 'lib')],
    sdkPath: _dartSdk(),
  );

  final offenders = await _switchesWithoutDefault(contexts, root);
  if (offenders.isNotEmpty) {
    stderr.writeln(
      'These switches over an enum of the core need a default case:\n'
      '  ${offenders.join('\n  ')}\n',
    );
    exitCode = 1;
  }

  final changed = <String>[];
  for (final package in packages) {
    final name = p.basename(package);
    final output = StringBuffer();
    final libraries =
        Directory(p.join(package, 'lib'))
            .listSync()
            .whereType<File>()
            .where((file) => file.path.endsWith('.dart'))
            .map((file) => p.normalize(file.path))
            .toList()
          ..sort();
    // What an earlier library of the package lists is only named by the next.
    final listed = <Element>{};
    for (final path in libraries) {
      final result = await contexts
          .contextFor(path)
          .currentSession
          .getResolvedLibrary(path);
      if (result is! ResolvedLibraryResult) {
        stderr.writeln('Cannot resolve $path: $result');
        exitCode = 2;
        return;
      }
      output.writeln('library package:$name/${p.basename(path)}');
      output.writeln();
      _writeLibrary(output, result.element, listed);
    }

    final file = File(p.join(snapshots.path, '$name.txt'));
    final next = output.toString();
    if (file.existsSync() && file.readAsStringSync() == next) continue;
    if (update) {
      file.writeAsStringSync(next);
      stdout.writeln('Wrote ${p.relative(file.path, from: root)}');
      continue;
    }
    changed.add(name);
    _printDifference(
      name,
      file.existsSync() ? file.readAsLinesSync() : const [],
      next.trimRight().split('\n'),
    );
  }

  if (changed.isEmpty) {
    if (!update) stdout.writeln('The public API is as listed.');
    return;
  }
  stderr.writeln(
    '\nThe public API of ${changed.join(', ')} changed. When that is '
    'intended, run\n'
    '    dart run tool/public_api/bin/public_api.dart --update\n'
    'commit the lists, and say in the changelog what changed.',
  );
  exitCode = 1;
}

/// Where a companion's `lib/` switches over a core enum that may grow and has no
/// default case.
Future<List<String>> _switchesWithoutDefault(
  AnalysisContextCollection contexts,
  String root,
) async {
  final offenders = <String>[];
  for (final context in contexts.contexts) {
    for (final path in context.contextRoot.analyzedFiles()) {
      if (!path.endsWith('.dart')) continue;
      final package = p.split(p.relative(path, from: root))[1];
      if (package == _core) continue;
      final result = await context.currentSession.getResolvedUnit(path);
      if (result is! ResolvedUnitResult) continue;
      result.unit.accept(
        _SwitchVisitor((offset) {
          final line = result.lineInfo.getLocation(offset).lineNumber;
          offenders.add('${p.relative(path, from: root)}:$line');
        }),
      );
    }
  }
  return offenders..sort();
}

const _core = 'flutter_layered_keyboard';

class _SwitchVisitor extends RecursiveAstVisitor<void> {
  _SwitchVisitor(this.report);

  final void Function(int offset) report;

  @override
  void visitSwitchExpression(SwitchExpression node) {
    super.visitSwitchExpression(node);
    if (!_mayGrow(node.expression.staticType)) return;
    final hasDefault = node.cases.any(
      (part) => _matchesAll(part.guardedPattern),
    );
    if (!hasDefault) report(node.offset);
  }

  @override
  void visitSwitchStatement(SwitchStatement node) {
    super.visitSwitchStatement(node);
    if (!_mayGrow(node.expression.staticType)) return;
    final hasDefault = node.members.any(
      (member) =>
          member is SwitchDefault ||
          member is SwitchPatternCase && _matchesAll(member.guardedPattern),
    );
    if (!hasDefault) report(node.offset);
  }

  static bool _matchesAll(GuardedPattern guarded) =>
      guarded.whenClause == null &&
      switch (guarded.pattern) {
        WildcardPattern(type: null) => true,
        DeclaredVariablePattern(type: null) => true,
        _ => false,
      };

  /// Whether [type] is an enum of the core whose docs don't call it closed.
  static bool _mayGrow(DartType? type) {
    final element = type?.element;
    return element is EnumElement &&
        element.library.uri.pathSegments.first == _core &&
        !(element.documentationComment ?? '').contains('/// Closed:');
  }
}

/// The Dart SDK this runs on.
String _dartSdk() => p.dirname(p.dirname(Platform.resolvedExecutable));

void _writeLibrary(
  StringBuffer output,
  LibraryElement library,
  Set<Element> listed,
) {
  final elements =
      library.exportNamespace.definedNames2.values
          .where((element) => !element.isPrivate && !_isInternal(element))
          // A variable's getter and setter share its entry.
          .map(
            (element) =>
                element is PropertyAccessorElement ? element.variable : element,
          )
          .toSet()
          .toList()
        ..sort((a, b) => a.displayName.compareTo(b.displayName));

  final exported = elements.toSet();
  for (final element in elements) {
    final package = element.library?.uri.pathSegments.first;
    if (package != library.uri.pathSegments.first) {
      output.writeln('export ${element.displayName} of package:$package');
      output.writeln();
      continue;
    }
    if (!listed.add(element)) {
      output.writeln('export ${element.displayName}');
      output.writeln();
      continue;
    }
    _writeElement(output, element, exported);
    output.writeln();
  }
}

void _writeElement(
  StringBuffer output,
  Element element,
  Set<Element> exported,
) {
  final marks = _marks(element);
  switch (element) {
    case InterfaceElement():
      output.writeln('$marks${_header(element)}');
      if (element is ClassElement && element.isSealed) {
        output.writeln(
          _isClosed(element, exported)
              ? '  closed: a switch needs no default'
              : '  may grow: a switch needs a default',
        );
      }
      if (element is EnumElement) {
        output.writeln(
          (element.documentationComment ?? '').contains('/// Closed:')
              ? '  closed: a switch needs no default'
              : '  may grow: a switch needs a default',
        );
      }
      final members = <String>[
        for (final constructor in element.constructors)
          if (_isPublic(constructor) && _isCallable(constructor, element))
            _constructor(constructor),
        if (element is EnumElement)
          for (final constant in element.constants)
            '${_marks(constant)}value ${constant.name}',
        for (final field in element.fields)
          if (_isPublic(field) &&
              !field.isEnumConstant &&
              !_isExpected(field, element))
            ..._property(field),
        for (final method in element.methods)
          if (_isPublic(method) && !_isExpected(method, element))
            '${_marks(method)}${method.isStatic ? 'static ' : ''}'
                '${method.isAbstract ? 'abstract ' : ''}'
                '${_function(method)}',
      ];
      _writeMembers(output, members, keepFirst: element is EnumElement);
    case ExtensionElement():
      output.writeln(
        '${marks}extension ${element.displayName} on '
        '${element.extendedType.getDisplayString()}',
      );
      _writeMembers(output, [
        for (final field in element.fields)
          if (_isPublic(field)) ..._property(field),
        for (final method in element.methods)
          if (_isPublic(method)) '${_marks(method)}${_function(method)}',
      ]);
    case TypeAliasElement():
      output.writeln(
        '${marks}typedef ${element.displayName}'
        '${_typeParameters(element.typeParameters)} = '
        '${_type(element.aliasedType)}',
      );
    case ExecutableElement():
      output.writeln('$marks${_function(element)}');
    case PropertyInducingElement():
      for (final line in _property(element)) {
        output.writeln(line);
      }
    default:
      output.writeln('$marks${element.displayString()}');
  }
}

void _writeMembers(
  StringBuffer output,
  List<String> members, {
  bool keepFirst = false,
}) {
  // Enum values keep their order: it is what `values` and `index` say.
  final values = [
    for (final member in members)
      if (keepFirst && member.contains('value ')) member,
  ];
  final rest = [
    for (final member in members)
      if (!values.contains(member)) member,
  ]..sort();
  for (final member in [...values, ...rest]) {
    output.writeln('  $member');
  }
}

String _header(InterfaceElement element) {
  final modifiers = switch (element) {
    ClassElement() => [
      if (element.isSealed) 'sealed' else if (element.isAbstract) 'abstract',
      if (element.isBase) 'base',
      if (element.isInterface) 'interface',
      if (element.isFinal) 'final',
      if (element.isMixinClass) 'mixin',
      'class',
    ],
    MixinElement() => [if (element.isBase) 'base', 'mixin'],
    EnumElement() => ['enum'],
    ExtensionTypeElement() => ['extension type'],
    _ => ['interface'],
  };
  final supertype = element.supertype;
  return [
    ...modifiers,
    '${element.displayName}${_typeParameters(element.typeParameters)}',
    if (supertype != null &&
        !supertype.isDartCoreObject &&
        element is! EnumElement)
      'extends ${_type(supertype)}',
    if (element is MixinElement)
      for (final constraint in element.superclassConstraints)
        if (!constraint.isDartCoreObject) 'on ${_type(constraint)}',
    if (element.mixins.isNotEmpty)
      'with ${element.mixins.map(_type).join(', ')}',
    if (element.interfaces.isNotEmpty)
      'implements ${element.interfaces.map(_type).join(', ')}',
  ].join(' ');
}

String _typeParameters(List<TypeParameterElement> parameters) =>
    parameters.isEmpty
    ? ''
    : '<${parameters.map((parameter) => parameter.displayString()).join(', ')}>';

String _constructor(ConstructorElement constructor) {
  final name = constructor.name;
  return '${_marks(constructor)}'
      '${constructor.isConst ? 'const ' : ''}'
      '${constructor.isFactory ? 'factory ' : ''}'
      'new${name == null || name == 'new' ? '' : '.$name'}'
      '${_parameters(constructor.formalParameters)}';
}

String _function(ExecutableElement element) =>
    '${_type(element.returnType)} ${element.displayName}'
    '${_typeParameters(element.typeParameters)}'
    '${_parameters(element.formalParameters)}';

List<String> _property(PropertyInducingElement property) {
  final getter = property.getter;
  final setter = property.setter;
  final type = _type(property.type);
  final prefix = [
    if (property is FieldElement && property.isStatic) 'static ',
    if (property is FieldElement && property.isAbstract) 'abstract ',
  ].join();
  if (property.isOriginDeclaration || property is TopLevelVariableElement) {
    final kind = property.isConst
        ? 'const '
        : property.isFinal || setter == null || setter.isPrivate
        ? 'final '
        : 'var ';
    return ['${_marks(property)}$prefix$kind$type ${property.displayName}'];
  }
  return [
    if (getter != null && _isPublic(getter))
      '${_marks(getter)}$prefix${getter.isAbstract ? 'abstract ' : ''}'
          '$type get ${property.displayName}',
    if (setter != null && _isPublic(setter))
      '${_marks(setter)}$prefix${setter.isAbstract ? 'abstract ' : ''}'
          'set ${property.displayName}($type)',
  ];
}

String _parameters(List<FormalParameterElement> parameters) {
  final required = <String>[];
  final positional = <String>[];
  final named = <String>[];
  for (final parameter in parameters) {
    final value = parameter.defaultValueCode;
    final text =
        '${_marks(parameter)}'
        '${parameter.isRequiredNamed ? 'required ' : ''}'
        '${_type(parameter.type)} ${parameter.displayName}'
        '${value == null ? '' : ' = ${value.replaceAll(RegExp(r'\s+'), ' ')}'}';
    if (parameter.isNamed) {
      named.add(text);
    } else if (parameter.isOptionalPositional) {
      positional.add(text);
    } else {
      required.add(text);
    }
  }
  // The order of named parameters means nothing to a caller.
  named.sort();
  return '(${[...required, if (positional.isNotEmpty) '[${positional.join(', ')}]', if (named.isNotEmpty) '{${named.join(', ')}}'].join(', ')})';
}

String _type(DartType type) => type.getDisplayString();

bool _isPublic(Element element) => !element.isPrivate && !_isInternal(element);

bool _isInternal(Element element) =>
    element.metadata.hasInternal || element.metadata.hasVisibleForTesting;

/// Whether user code can name [constructor]: an abstract class that states none
/// has one only for the classes that extend it, and an enum none at all.
bool _isCallable(ConstructorElement constructor, InterfaceElement element) =>
    element is! EnumElement &&
    !(constructor.isOriginImplicitDefault &&
        element is ClassElement &&
        element.isAbstract);

/// Members that every value class or enum has, which would only be noise.
bool _isExpected(Element member, InterfaceElement element) =>
    const {'==', 'hashCode', 'toString'}.contains(member.displayName) ||
    element is EnumElement && member.displayName == 'values';

/// Whether every direct subtype of the sealed [element] is in [exported], which
/// is what lets user code switch over it without a default.
bool _isClosed(ClassElement element, Set<Element> exported) => element
    .library
    .classes
    .where(
      (other) => other.allSupertypes.any((type) => type.element == element),
    )
    .every((other) => other.isPrivate ? false : exported.contains(other));

/// What a user of the package is warned about at this declaration.
String _marks(Element element) => [
  if (element.metadata.hasExperimental) '@experimental ',
  if (element.metadata.hasDeprecated) '@deprecated ',
].join();

void _printDifference(String name, List<String> before, List<String> after) {
  final old = _qualified(before);
  final now = _qualified(after);
  stdout.writeln('\n$name:');
  for (final line in old.difference(now)) {
    stdout.writeln('  - $line');
  }
  for (final line in now.difference(old)) {
    stdout.writeln('  + $line');
  }
}

/// Each line, with the declaration it belongs to in front of a member.
Set<String> _qualified(List<String> lines) {
  var owner = '';
  return {
    for (final line in lines)
      if (line.startsWith('  '))
        '$owner > ${line.trim()}'
      else if (line.isNotEmpty)
        owner = line,
  };
}
