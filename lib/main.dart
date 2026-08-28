// =============================================================================
//  PDM-307 · Tema 3 · Ejemplo 4 de 5
//  APLICACIÓN CRUD COMPLETA CONTRA UN API REST  (todo en un solo archivo)
//  -----------------------------------------------------------------------
//  Incluye las tres capas que se exigen en el trabajo práctico:
//     MODELO    -> class Post con fromJson / toJson / copyWith
//     SERVICIO  -> class PostService con GET, POST, PUT, PATCH y DELETE
//     INTERFAZ  -> lista, detalle y formulario con los cuatro estados
//
//  En un proyecto real cada bloque va en su propio archivo:
//     lib/models/post.dart · lib/services/post_service.dart · lib/screens/...
//  Aquí están juntos únicamente para poder pegarlo en DartPad.
//
//  API de prueba: https://jsonplaceholder.typicode.com
//  Aviso: ese servicio SIMULA la escritura. Responde 200/201 correctamente,
//  pero no guarda nada, así que un registro creado no aparecerá luego en la
//  lista. El código sí es el correcto para un backend real.
//
//  Cómo usarlo:
//    · DartPad  -> https://dartpad.dev  · pega todo el archivo y presiona Run
//    · Proyecto -> flutter pub add http  y reemplaza lib/main.dart
//
//  Autor: Ing. Cristian Miguel Reynolds Muriel · INTFOSIN "Khana Marka"
//  Flutter 3.41.7 · Dart 3.11 · http 1.6.0
// =============================================================================

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() => runApp(const AppCrud());

// =============================================================================
// CAPA 1 · MODELO          (en el proyecto: lib/models/post.dart)
// =============================================================================

class Post {
  final int id;
  final int userId;
  final String title;
  final String body;

  const Post({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
  });

  /// JSON -> objeto Dart.
  /// Se usan valores por omisión para que una respuesta incompleta
  /// no rompa la pantalla.
  factory Post.fromJson(Map<String, dynamic> json) {
    return Post(
      id: json['id'] as int? ?? 0,
      userId: json['userId'] as int? ?? 0,
      title: json['title'] as String? ?? '(sin título)',
      body: json['body'] as String? ?? '',
    );
  }

  /// Objeto Dart -> JSON (lo que se manda en el body de POST y PUT).
  Map<String, dynamic> toJson() => {
    'id': id,
    'userId': userId,
    'title': title,
    'body': body,
  };

  Post copyWith({int? id, int? userId, String? title, String? body}) => Post(
    id: id ?? this.id,
    userId: userId ?? this.userId,
    title: title ?? this.title,
    body: body ?? this.body,
  );
}

// =============================================================================
// CAPA 2 · SERVICIO        (en el proyecto: lib/services/...)
// =============================================================================

/// Excepción propia: traduce los errores técnicos a mensajes para el usuario.
class ApiException implements Exception {
  final String mensaje;
  final int codigo;

  const ApiException(this.mensaje, [this.codigo = 0]);

  factory ApiException.desdeEstado(int codigo) {
    final texto = switch (codigo) {
      400 => 'La solicitud contiene datos inválidos',
      401 => 'Tu sesión venció, vuelve a iniciar sesión',
      403 => 'No tienes permiso para esta operación',
      404 => 'No encontramos la información solicitada',
      422 => 'Revisa los datos del formulario',
      429 => 'Demasiadas peticiones, intenta en unos segundos',
      >= 500 => 'El servidor no está disponible en este momento',
      _ => 'Ocurrió un error inesperado (código $codigo)',
    };
    return ApiException(texto, codigo);
  }

  @override
  String toString() => mensaje;
}

class PostService {
  static const String _host = 'jsonplaceholder.typicode.com';
  static const Duration _espera = Duration(seconds: 10);
  static const Map<String, String> _cabeceras = {
    'Content-Type': 'application/json; charset=UTF-8',
    'Accept': 'application/json',
    // En un API con autenticación aquí iría:
    // 'Authorization': 'Bearer $token',
  };

  final http.Client _client;

  /// El Client se recibe por parámetro para poder inyectar un MockClient
  /// en las pruebas unitarias.
  PostService({http.Client? client}) : _client = client ?? http.Client();

  // ---------------------------------------------------------------- READ ----

  Future<List<Post>> obtenerPosts({int limite = 15, int pagina = 1}) async {
    final url = Uri.https(_host, '/posts', {
      '_limit': '$limite',
      '_page': '$pagina',
    });

    final res = await _enviar(() => _client.get(url, headers: _cabeceras));

    if (res.statusCode != 200) throw ApiException.desdeEstado(res.statusCode);

    final datos = jsonDecode(utf8.decode(res.bodyBytes)) as List<dynamic>;
    return datos
        .map((e) => Post.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Post> obtenerPost(int id) async {
    final url = Uri.https(_host, '/posts/$id');
    final res = await _enviar(() => _client.get(url, headers: _cabeceras));

    if (res.statusCode != 200) throw ApiException.desdeEstado(res.statusCode);

    return Post.fromJson(
      jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>,
    );
  }

  // -------------------------------------------------------------- CREATE ----

  Future<Post> crear(Post post) async {
    final url = Uri.https(_host, '/posts');
    final res = await _enviar(
          () => _client.post(
        url,
        headers: _cabeceras,
        body: jsonEncode(post.toJson()), // SIEMPRE codificado
      ),
    );

    if (res.statusCode != 201) throw ApiException.desdeEstado(res.statusCode);

    return Post.fromJson(
      jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>,
    );
  }

  // -------------------------------------------------------------- UPDATE ----

  Future<Post> actualizar(Post post) async {
    final url = Uri.https(_host, '/posts/${post.id}');
    final res = await _enviar(
          () => _client.put(
        url,
        headers: _cabeceras,
        body: jsonEncode(post.toJson()),
      ),
    );

    if (res.statusCode != 200) throw ApiException.desdeEstado(res.statusCode);

    return Post.fromJson(
      jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>,
    );
  }

  /// PATCH: envía solo el campo modificado.
  Future<Post> actualizarTitulo(int id, String titulo) async {
    final url = Uri.https(_host, '/posts/$id');
    final res = await _enviar(
          () => _client.patch(
        url,
        headers: _cabeceras,
        body: jsonEncode({'title': titulo}),
      ),
    );

    if (res.statusCode != 200) throw ApiException.desdeEstado(res.statusCode);

    return Post.fromJson(
      jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>,
    );
  }

  // -------------------------------------------------------------- DELETE ----

  Future<void> eliminar(int id) async {
    final url = Uri.https(_host, '/posts/$id');
    final res = await _enviar(() => _client.delete(url, headers: _cabeceras));

    if (res.statusCode != 200 && res.statusCode != 204) {
      throw ApiException.desdeEstado(res.statusCode);
    }
  }

  // ------------------------------------------------- Infraestructura común ---

  /// Aplica el timeout y traduce los errores de red a ApiException.
  ///
  /// Nota: en una app móvil real conviene capturar además SocketException
  /// (import 'dart:io'). No se hace aquí porque dart:io no existe en la web
  /// ni en DartPad; http.ClientException cubre el caso en ambos entornos.
  Future<http.Response> _enviar(
      Future<http.Response> Function() peticion,
      ) async {
    try {
      return await peticion().timeout(_espera);
    } on TimeoutException {
      throw const ApiException('El servidor tardó demasiado en responder');
    } on http.ClientException catch (e) {
      throw ApiException('Sin conexión a Internet (${e.message})');
    } on FormatException {
      throw const ApiException('La respuesta del servidor no es JSON válido');
    }
  }

  void dispose() => _client.close();
}

// =============================================================================
// CAPA 3 · INTERFAZ        (en el proyecto: lib/screens/... y lib/widgets/...)
// =============================================================================

class AppCrud extends StatelessWidget {
  const AppCrud({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PDM-307 · CRUD REST',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFFA6161C),
        brightness: Brightness.light,
      ),
      home: const PantallaLista(),
    );
  }
}

// ------------------------------ Widgets de estado ---------------------------

class VistaCargando extends StatelessWidget {
  final String mensaje;
  const VistaCargando({super.key, this.mensaje = 'Cargando...'});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(mensaje),
        ],
      ),
    );
  }
}

class VistaError extends StatelessWidget {
  final String mensaje;
  final VoidCallback onReintentar;

  const VistaError({
    super.key,
    required this.mensaje,
    required this.onReintentar,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off,
                size: 56, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 16),
            Text(mensaje, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onReintentar,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------ Pantalla: LISTA -----------------------------

class PantallaLista extends StatefulWidget {
  const PantallaLista({super.key});

  @override
  State<PantallaLista> createState() => _PantallaListaState();
}

class _PantallaListaState extends State<PantallaLista> {
  final PostService _service = PostService();
  late Future<List<Post>> _futuro;

  @override
  void initState() {
    super.initState();
    // La petición se dispara UNA sola vez, nunca dentro de build().
    _futuro = _service.obtenerPosts();
  }

  @override
  void dispose() {
    _service.dispose(); // cierra el Client y libera el socket
    super.dispose();
  }

  void _recargar() {
    setState(() => _futuro = _service.obtenerPosts());
  }

  void _avisar(String texto) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> _confirmarEliminacion(Post post) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar publicación'),
        content: Text('¿Seguro que deseas eliminar "${post.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmado != true) return;

    try {
      await _service.eliminar(post.id);
      if (!mounted) return;
      _avisar('Se eliminó la publicación ${post.id}');
      _recargar();
    } on ApiException catch (e) {
      if (!mounted) return;
      _avisar(e.mensaje);
    }
  }

  Future<void> _abrirFormulario({Post? post}) async {
    final huboCambios = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PantallaFormulario(post: post)),
    );
    if (huboCambios == true && mounted) _recargar();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('4 · CRUD con API REST'),
        backgroundColor: tema.colorScheme.primary,
        foregroundColor: tema.colorScheme.onPrimary,
        actions: [
          IconButton(
            tooltip: 'Recargar',
            onPressed: _recargar,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirFormulario(),
        icon: const Icon(Icons.add),
        label: const Text('Nueva'),
      ),
      body: FutureBuilder<List<Post>>(
        future: _futuro,
        builder: (context, snapshot) {
          // ESTADO 1 · cargando
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const VistaCargando(mensaje: 'Consultando el API...');
          }

          // ESTADO 2 · error
          if (snapshot.hasError) {
            return VistaError(
              mensaje: '${snapshot.error}',
              onReintentar: _recargar,
            );
          }

          final posts = snapshot.data ?? const <Post>[];

          // ESTADO 3 · vacío
          if (posts.isEmpty) {
            return const Center(child: Text('No hay publicaciones todavía'));
          }

          // ESTADO 4 · con datos
          return RefreshIndicator(
            onRefresh: () async => _recargar(),
            child: ListView.separated(
              itemCount: posts.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final post = posts[i];
                return ListTile(
                  leading: CircleAvatar(child: Text('${post.id}')),
                  title: Text(
                    post.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    post.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Editar',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _abrirFormulario(post: post),
                      ),
                      IconButton(
                        tooltip: 'Eliminar',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _confirmarEliminacion(post),
                      ),
                    ],
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PantallaDetalle(id: post.id),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}

// ----------------------------- Pantalla: DETALLE ----------------------------

class PantallaDetalle extends StatefulWidget {
  final int id;
  const PantallaDetalle({super.key, required this.id});

  @override
  State<PantallaDetalle> createState() => _PantallaDetalleState();
}

class _PantallaDetalleState extends State<PantallaDetalle> {
  final PostService _service = PostService();
  late Future<Post> _futuro;

  @override
  void initState() {
    super.initState();
    _futuro = _service.obtenerPost(widget.id);
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Publicación #${widget.id}')),
      body: FutureBuilder<Post>(
        future: _futuro,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const VistaCargando();
          }
          if (snapshot.hasError) {
            return VistaError(
              mensaje: '${snapshot.error}',
              onReintentar: () => setState(
                    () => _futuro = _service.obtenerPost(widget.id),
              ),
            );
          }

          final post = snapshot.data!;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(post.title,
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 10),
                Chip(label: Text('Autor #${post.userId}')),
                const SizedBox(height: 18),
                Text(post.body,
                    style: Theme.of(context).textTheme.bodyLarge),
                const SizedBox(height: 28),
                const Divider(),
                const SizedBox(height: 8),
                Text(
                  'GET /posts/${post.id}',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: Color(0xFF02569B),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------- Pantalla: FORMULARIO --------------------------

class PantallaFormulario extends StatefulWidget {
  /// Si llega un post, la pantalla trabaja en modo edición (PUT);
  /// si llega null, en modo creación (POST).
  final Post? post;
  const PantallaFormulario({super.key, this.post});

  @override
  State<PantallaFormulario> createState() => _PantallaFormularioState();
}

class _PantallaFormularioState extends State<PantallaFormulario> {
  final _formKey = GlobalKey<FormState>();
  final _service = PostService();

  late final TextEditingController _titulo =
  TextEditingController(text: widget.post?.title ?? '');
  late final TextEditingController _cuerpo =
  TextEditingController(text: widget.post?.body ?? '');

  bool _guardando = false;
  String? _errorServidor;

  bool get _esEdicion => widget.post != null;

  @override
  void dispose() {
    _titulo.dispose();
    _cuerpo.dispose();
    _service.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _guardando = true;
      _errorServidor = null;
    });

    final post = Post(
      id: widget.post?.id ?? 0,
      userId: 1,
      title: _titulo.text.trim(),
      body: _cuerpo.text.trim(),
    );

    try {
      final guardado =
      _esEdicion ? await _service.actualizar(post) : await _service.crear(post);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _esEdicion
                ? 'Actualizado (HTTP 200) · id ${guardado.id}'
                : 'Creado (HTTP 201) · id asignado por el servidor: ${guardado.id}',
          ),
        ),
      );
      Navigator.pop(context, true); // devuelve true: hubo cambios
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _errorServidor = e.mensaje;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_esEdicion ? 'Editar publicación' : 'Nueva publicación'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              _esEdicion
                  ? 'PUT /posts/${widget.post!.id}'
                  : 'POST /posts',
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                color: Color(0xFF02569B),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _titulo,
              decoration: const InputDecoration(
                labelText: 'Título',
                border: OutlineInputBorder(),
              ),
              validator: (v) => (v == null || v.trim().length < 4)
                  ? 'Escribe al menos 4 caracteres'
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _cuerpo,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Contenido',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
              validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Campo obligatorio' : null,
            ),
            if (_errorServidor != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFBEEEE),
                  border: Border.all(color: const Color(0xFFA6161C)),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Color(0xFFA6161C)),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_errorServidor!)),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _guardando ? null : _guardar,
              icon: _guardando
                  ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
                  : const Icon(Icons.save_outlined),
              label: Text(_guardando ? 'Enviando...' : 'Guardar'),
            ),
          ],
        ),
      ),
    );
  }
}
