import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';

typedef Site = ({String path, String owner, int line, bool root});

/// Compare widget builders with other builders and with inline copies.
/// Inline-only similarities are useful for review, but often intentional.
class UiReuseCheck {
  final _sites = <String, List<Site>>{};

  void add(String path, String source) {
    final result = parseString(content: source, path: path);

    void visit(AstNode node, String owner, AstNode? root) {
      if (node is ClassDeclaration) owner = node.namePart.typeName.lexeme;
      if (node is MethodDeclaration) {
        final name = node.name.lexeme;
        owner = owner.isEmpty ? name : '$owner.$name';
        root = name == 'build' || _returnsWidget(node.returnType)
            ? _returnedTree(node.body)
            : null;
      } else if (node is FunctionDeclaration) {
        owner = node.name.lexeme;
        root = _returnsWidget(node.returnType)
            ? _returnedTree(node.functionExpression.body)
            : null;
      }
      if (root != null && (node == root || _isCall(node))) {
        final key = _signature(node, node == root);
        if (key != null) {
          (_sites[key] ??= []).add((
            path: path,
            owner: owner,
            line: result.lineInfo.getLocation(node.offset).lineNumber,
            root: node == root,
          ));
        }
      }
      for (final child in node.childEntities.whereType<AstNode>()) {
        visit(child, owner, root);
      }
    }

    visit(result.unit, '', null);
  }

  Iterable<List<Site>> get duplicates => _sites.values.where(
    (sites) => sites.length > 1 && sites.any((s) => s.root),
  );

  Iterable<List<Site>> get inlineCandidates => _sites.values.where(
    (sites) =>
        sites.length > 1 &&
        !sites.any((s) => s.root) &&
        sites.map((s) => (s.path, s.owner)).toSet().length > 1,
  );
}

bool _returnsWidget(TypeAnnotation? type) =>
    type is NamedType &&
    const {'Widget', 'PreferredSizeWidget'}.contains(type.name.lexeme);

bool _isCall(AstNode? node) =>
    node is MethodInvocation || node is InstanceCreationExpression;

/// Match an expression-bodied widget against a block-bodied one. When a
/// widget returns a variable or a conditional, compare its whole body.
AstNode _returnedTree(FunctionBody body) {
  final value = switch (body) {
    ExpressionFunctionBody() => body.expression,
    BlockFunctionBody() =>
      body.block.statements.whereType<ReturnStatement>().lastOrNull?.expression,
    _ => null,
  };
  return _isCall(value) ? value! : body;
}

final _constructor = RegExp(r'^_?[A-Z]');
final _literalTypes = {
  TokenType.STRING,
  TokenType.DOUBLE,
  TokenType.INT,
  TokenType.HEXADECIMAL,
};

/// Keep widget types, named arguments and member names. Ignore data bindings,
/// text, dimensions and optional formatting so renaming a copy still matches.
String? _signature(AstNode node, bool root) {
  var token = node.beginToken;
  if (token.lexeme == 'const' || token.lexeme == 'new') token = token.next!;
  if (node is Expression && !_constructor.hasMatch(token.lexeme)) return null;
  final pieces = <String>[];
  final literals = <String>[];
  var constructors = 0;
  while (true) {
    final value = token.lexeme;
    final next = token.next?.lexeme;
    final namedCall = next == '.' && token.next?.next?.next?.lexeme == '(';
    if (token.isIdentifier &&
        _constructor.hasMatch(value) &&
        (next == '(' || (namedCall && token.next?.next?.lexeme != 'of'))) {
      constructors++;
    }
    if (value == 'const' ||
        value == 'new' ||
        (value == ',' && (next == ')' || next == ']' || next == '}'))) {
      // Ignore redundant syntax.
    } else if (_literalTypes.contains(token.type)) {
      literals.add(value);
      pieces.add(token.type == TokenType.STRING ? '#text' : '#number');
    } else if (token.isIdentifier &&
        !_constructor.hasMatch(value) &&
        next != ':' &&
        token.previous?.lexeme != '.') {
      pieces.add('#value');
    } else {
      pieces.add(value);
    }
    if (identical(token, node.endToken)) break;
    token = token.next!;
  }
  // Leave trivial wrappers and framework idioms such as Center(Text(...)) alone.
  if (constructors < (root ? 2 : 5) || pieces.length < 24) {
    return null;
  }
  // Small rows frequently have distinct labels and little structure.
  // Require matching literal values for those, even across two builders.
  if (constructors < 4) pieces.addAll(literals);
  return pieces.join(' ');
}
