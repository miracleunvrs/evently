import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

// Week 3: the same reversible local favorite expressed three ways.
class LocalFavorite extends StatefulWidget {
  const LocalFavorite({super.key});
  @override
  State<LocalFavorite> createState() => _LocalFavoriteState();
}

class _LocalFavoriteState extends State<LocalFavorite> {
  bool selected = false;
  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: () => setState(() => selected = !selected),
    icon: Icon(selected ? Icons.favorite : Icons.favorite_border),
  );
}

class InheritedFavorite extends InheritedWidget {
  const InheritedFavorite({
    super.key,
    required this.selected,
    required this.toggle,
    required super.child,
  });
  final bool selected;
  final VoidCallback toggle;
  static InheritedFavorite of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<InheritedFavorite>()!;
  @override
  bool updateShouldNotify(InheritedFavorite oldWidget) =>
      selected != oldWidget.selected;
}

class InheritedFavoriteHost extends StatefulWidget {
  const InheritedFavoriteHost({super.key});
  @override
  State<InheritedFavoriteHost> createState() => _InheritedFavoriteHostState();
}

class _InheritedFavoriteHostState extends State<InheritedFavoriteHost> {
  bool selected = false;
  @override
  Widget build(BuildContext context) => InheritedFavorite(
    selected: selected,
    toggle: () => setState(() => selected = !selected),
    child: Builder(
      builder: (context) {
        final state = InheritedFavorite.of(context);
        return IconButton(
          onPressed: state.toggle,
          icon: Icon(state.selected ? Icons.favorite : Icons.favorite_border),
        );
      },
    ),
  );
}

class FavoriteModel extends ChangeNotifier {
  bool selected = false;
  void toggle() {
    selected = !selected;
    notifyListeners();
  }
}

class ProviderFavorite extends StatelessWidget {
  const ProviderFavorite({super.key});
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => FavoriteModel(),
    child: Consumer<FavoriteModel>(
      builder: (_, model, __) => IconButton(
        onPressed: model.toggle,
        icon: Icon(model.selected ? Icons.favorite : Icons.favorite_border),
      ),
    ),
  );
}
