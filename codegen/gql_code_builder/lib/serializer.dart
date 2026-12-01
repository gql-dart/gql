import "package:analyzer/dart/element/element.dart";
import "package:analyzer/dart/element/type.dart";
import "package:code_builder/code_builder.dart";

const _builtCollectionUrl = "package:built_collection/built_collection.dart";
const _serializerUrl = "package:built_value/serializer.dart";

Library buildSerializerLibrary(
  Set<ClassElement> builtClasses,
  String partDirectiveUrl,
  Set<Expression> additionalSerializers, {
  Expression? externalSerializers,
}) =>
    Library(
      (b) => b
        ..directives.add(Directive.part(partDirectiveUrl))
        ..body.addAll([
          declareFinal(
            "_serializersBuilder",
            type: refer(
                "SerializersBuilder", "package:built_value/serializer.dart"),
          )
              .assign(
                refer(r"_$serializers"),
              )
              .property("toBuilder")
              .call([])
              .withCustomSerializers(additionalSerializers)
              .withListBuilderFactories(_tristateListTypes(builtClasses))
              .applyIf(
                externalSerializers != null,
                (expr) => expr.cascade("addAll").call([externalSerializers!]),
              )
              .cascade("addPlugin")
              .call([
                refer(
                  "StandardJsonPlugin",
                  "package:built_value/standard_json_plugin.dart",
                ).call([])
              ])
              .statement,
          refer("@SerializersFor", "package:built_value/serializer.dart").call([
            literalList(
              builtClasses
                  .map<Reference>(
                    (c) => refer(c.name!, c.library.uri.toString()),
                  )
                  .toList()
                ..sort((a, b) => a.symbol!.compareTo(b.symbol!)),
            )
          ]),
          declareFinal("serializers",
                  type: refer(
                      "Serializers", "package:built_value/serializer.dart"))
              .assign(refer("_serializersBuilder"))
              .property("build")
              .call([]).statement,
        ]),
    );

/// `@SerializersFor` registers builder factories only for fields typed as a
/// collection. Tristate fields are typed `Value<BuiltList<T>>`, so their list
/// builders are collected here, using the same `FullType` the tristate
/// serializer passes to `deserialize`.
Set<TypeReference> _tristateListTypes(Set<ClassElement> builtClasses) {
  final listTypes = <TypeReference>{};

  void collect(DartType type) {
    if (type is! InterfaceType || !_isBuiltList(type)) return;
    listTypes.add(_typeReference(type));
    collect(type.typeArguments.single);
  }

  for (final builtClass in builtClasses) {
    for (final field in builtClass.fields) {
      final type = field.type;
      if (!field.isStatic && type is InterfaceType && _isTristateValue(type)) {
        collect(type.typeArguments.single);
      }
    }
  }

  return listTypes;
}

bool _isTristateValue(InterfaceType type) =>
    type.element.name == "Value" &&
    type.element.library.uri
        .toString()
        .startsWith("package:gql_tristate_value/");

bool _isBuiltList(InterfaceType type) =>
    type.element.name == "BuiltList" &&
    type.element.library.uri.toString().startsWith("package:built_collection/");

TypeReference _typeReference(InterfaceType type) => TypeReference(
      (b) => b
        ..symbol = type.element.name
        ..url = _isBuiltList(type)
            ? _builtCollectionUrl
            : type.element.library.uri.toString()
        ..types.addAll(
          type.typeArguments.whereType<InterfaceType>().map(_typeReference),
        ),
    );

Expression _fullType(TypeReference type, {bool isConst = false}) {
  final args = [
    refer(type.symbol, type.url),
    if (type.types.isNotEmpty)
      literalList(type.types.map((t) => _fullType(t as TypeReference))),
  ];
  final fullType = refer("FullType", _serializerUrl);
  return isConst ? fullType.constInstance(args) : fullType.call(args);
}

extension on Expression {
  Expression applyIf(
    bool condition,
    Expression Function(Expression) wrap,
  ) =>
      condition ? wrap(this) : this;

  Expression withCustomSerializers(
    Set<Expression> customSerializers,
  ) =>
      customSerializers.fold(
        this,
        (exp, serializer) => exp.cascade("add").call([serializer]),
      );

  Expression withListBuilderFactories(
    Set<TypeReference> listTypes,
  ) =>
      listTypes.fold(
        this,
        (exp, listType) => exp.cascade("addBuilderFactory").call([
          _fullType(listType, isConst: true),
          Method(
            (b) => b
              ..lambda = true
              ..body = TypeReference(
                (b) => b
                  ..symbol = "ListBuilder"
                  ..url = _builtCollectionUrl
                  ..types.addAll(listType.types),
              ).newInstance([]).code,
          ).closure,
        ]),
      );
}
