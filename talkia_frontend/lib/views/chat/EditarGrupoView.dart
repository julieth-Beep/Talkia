import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../viewmodels/chat_viewmodel.dart';
import '../../widgets/url_helper.dart';

class EditarGrupoView extends StatefulWidget {
  final String conversacionId;
  final String nombreActual;
  final String? fotoUrlActual;
  final List<Map<String, dynamic>> participantesActuales;

  const EditarGrupoView({
    super.key,
    required this.conversacionId,
    required this.nombreActual,
    this.fotoUrlActual,
    required this.participantesActuales,
  });

  @override
  State<EditarGrupoView> createState() => _EditarGrupoViewState();
}

class _EditarGrupoViewState extends State<EditarGrupoView> {
  late TextEditingController _nombreController;
  Uint8List? _nuevaFotoBytes;
  String? _nuevoNombreArchivo;
  bool _guardando = false;
  late List<Map<String, dynamic>> _participantes;

  @override
  void initState() {
    super.initState();
    _nombreController = TextEditingController(text: widget.nombreActual);
    _participantes = List.from(widget.participantesActuales);
  }

  @override
  void dispose() {
    _nombreController.dispose();
    super.dispose();
  }

  Future<void> _seleccionarFoto() async {
    final picker = ImagePicker();
    final imagen = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (imagen == null) return;

    final bytes = await imagen.readAsBytes();
    setState(() {
      _nuevaFotoBytes = bytes;
      _nuevoNombreArchivo = imagen.name;
    });
  }

    Future<void> _guardarCambios() async {
    setState(() => _guardando = true);
    final chatVM = context.read<ChatViewModel>();

    final grupo = await chatVM.editarGrupo(
      conversacionId: widget.conversacionId,
      nombre: _nombreController.text.trim(),
      fotoBytes: _nuevaFotoBytes,
      nombreArchivoFoto: _nuevoNombreArchivo,
    );

    if (!mounted) return;
    setState(() => _guardando = false);

    if (grupo != null) {
      Navigator.pop(context, grupo); // devuelve el grupo actualizado
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(chatVM.errorMessage ?? 'Error al guardar')),
      );
    }
  }

  Future<void> _eliminarParticipante(String uid) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text("Eliminar participante"),
        content: const Text("¿Quitar a este usuario del grupo?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text("Cancelar")),
          ElevatedButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text("Eliminar")),
        ],
      ),
    );

    if (confirmado != true || !mounted) return;

    final chatVM = context.read<ChatViewModel>();
    final exito = await chatVM.eliminarParticipanteGrupo(
      conversacionId: widget.conversacionId,
      uid: uid,
    );

    if (!mounted) return;
    if (exito) {
      setState(() {
        _participantes.removeWhere((p) => p['id'] == uid);
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(chatVM.errorMessage ?? 'Error al eliminar')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final fotoUrl = _nuevaFotoBytes == null ? UrlHelper.completar(widget.fotoUrlActual ?? '') : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Editar grupo"),
        actions: [
          TextButton(
            onPressed: _guardando ? null : _guardarCambios,
            child: _guardando
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text("Guardar"),
          ),
        ],
      ),
      body: ListView(
        children: [
          const SizedBox(height: 20),
          Center(
            child: GestureDetector(
              onTap: _seleccionarFoto,
              child: Stack(
                children: [
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.grey.shade200),
                    child: ClipOval(
                      child: _nuevaFotoBytes != null
                          ? Image.memory(_nuevaFotoBytes!, fit: BoxFit.cover)
                          : (fotoUrl != null && fotoUrl.isNotEmpty
                              ? Image.network(fotoUrl, fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => const Icon(Icons.group, size: 48))
                              : const Icon(Icons.group, size: 48)),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(color: Colors.indigo, shape: BoxShape.circle),
                      child: const Icon(Icons.camera_alt, color: Colors.white, size: 18),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: TextField(
              controller: _nombreController,
              decoration: const InputDecoration(
                labelText: "Nombre del grupo",
                border: OutlineInputBorder(),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text("Participantes", style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          ..._participantes.map((p) {
            final nombre = "${p['nombre'] ?? ''} ${p['apellido'] ?? ''}".trim();
            final esCreador = p['esCreador'] == true;
            return ListTile(
              title: Text(nombre.isEmpty ? "Usuario" : nombre),
              subtitle: p['username'] != null ? Text("@${p['username']}") : null,
              trailing: esCreador
                  ? const Text("Admin")
                  : IconButton(
                      icon: const Icon(Icons.remove_circle_outline, color: Colors.red),
                      onPressed: () => _eliminarParticipante(p['id']),
                    ),
            );
          }),
        ],
      ),
    );
  }
}