import "package:code_builder/code_builder.dart";
import "package:gql/language.dart";
import "package:gql_code_builder/source.dart";
import "package:gql_code_builder/var.dart";
import "package:test/test.dart";

void main() {
  final schema = SourceNode(
    url: "package:example/schema.graphql",
    document: parseString("""
      enum Direction { ASC DESC }
      input TaskSort { direction: Direction! }
      type Query { tasks: [String!]! }
    """),
  );
  final operation = SourceNode(
    url: "package:example/tasks.graphql",
    document: parseString(r"""
      query Tasks(
        $sorting: [TaskSort!]! = [{ direction: DESC }]
        $strict: [TaskSort!]!
        $flag: Boolean! = false
        $nullable: String
      ) {
        tasks
      }
    """),
  );

  for (final mode in TriStateValueConfig.values) {
    test("defaulted operation variables can be omitted in ${mode.name} mode",
        () {
      final generated = buildVarLibrary(
        operation,
        schema,
        "tasks.var.gql.g.dart",
        {},
        mode,
        true,
      );
      final classes = generated.body.whereType<Class>();
      final variables =
          classes.singleWhere((value) => value.name == "GTasksVars");
      TypeReference typeOf(String name) => variables.methods
          .singleWhere((method) => method.name == name)
          .returns! as TypeReference;

      final sorting = typeOf("sorting");
      expect(sorting.isNullable, isTrue);
      expect((sorting.types.single as TypeReference).isNullable, isFalse);
      expect(typeOf("strict").isNullable, isFalse);
      expect(typeOf("flag").isNullable, isTrue);

      final create = variables.constructors.singleWhere(
        (constructor) => constructor.name == "create",
      );
      expect(
          create.optionalParameters
              .singleWhere((p) => p.name == "sorting")
              .required,
          isFalse);
      expect(
          create.optionalParameters
              .singleWhere((p) => p.name == "strict")
              .required,
          isTrue);

      if (mode == TriStateValueConfig.onAllNullableFields) {
        expect(typeOf("nullable").symbol, "Value");
        final serializer = classes.singleWhere(
          (value) => value.name == "GTasksVarsSerializer",
        );
        final code = serializer.accept(DartEmitter()).toString();
        expect(code, contains("if (object.sorting != null)"));
        expect(code, isNot(contains("if (object.strict != null)")));
      }
    });
  }
}
