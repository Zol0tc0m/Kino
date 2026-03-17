import 'dart:io';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Hive.initFlutter();
  Hive.registerAdapter(MovieAdapter());
  await Hive.openBox<Movie>('moviesBox');

  final prefs = await SharedPreferences.getInstance();
  final isDarkMode = prefs.getBool('isDarkMode') ?? false;

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider(isDarkMode, prefs)),
        ChangeNotifierProvider(create: (_) => MovieProvider()),
      ],
      child: const MyApp(),
    ),
  );
}

class Movie {
  String id;
  String title;
  String year;
  String genre;
  String? imagePath;

  Movie({
    required this.id,
    required this.title,
    required this.year,
    required this.genre,
    this.imagePath,
  });
}

class MovieAdapter extends TypeAdapter<Movie> {
  @override
  final int typeId = 0;

  @override
  Movie read(BinaryReader reader) {
    return Movie(
      id: reader.readString(),
      title: reader.readString(),
      year: reader.readString(),
      genre: reader.readString(),
      imagePath: reader.readString(),
    );
  }

  @override
  void write(BinaryWriter writer, Movie obj) {
    writer.writeString(obj.id);
    writer.writeString(obj.title);
    writer.writeString(obj.year);
    writer.writeString(obj.genre);
    writer.writeString(obj.imagePath ?? '');
  }
}

class ThemeProvider extends ChangeNotifier {
  bool _isDarkMode;
  final SharedPreferences _prefs;

  ThemeProvider(this._isDarkMode, this._prefs);

  bool get isDarkMode => _isDarkMode;

  void toggleTheme() {
    _isDarkMode = !_isDarkMode;
    _prefs.setBool('isDarkMode', _isDarkMode);
    notifyListeners();
  }
}

class MovieProvider extends ChangeNotifier {
  final Box<Movie> _movieBox = Hive.box<Movie>('moviesBox');

  List<Movie> get movies => _movieBox.values.toList();

  void addMovie(Movie movie) {
    _movieBox.put(movie.id, movie);
    notifyListeners();
  }

  void updateMovie(Movie movie) {
    _movieBox.put(movie.id, movie);
    notifyListeners();
  }

  void deleteMovie(String id) {
    _movieBox.delete(id);
    notifyListeners();
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    return MaterialApp(
      title: 'Мои Фильмы',
      theme: themeProvider.isDarkMode ? ThemeData.dark() : ThemeData.light(),
      home: const MovieListScreen(),
    );
  }
}

class MovieListScreen extends StatelessWidget {
  const MovieListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final movieProvider = Provider.of<MovieProvider>(context);
    final movies = movieProvider.movies;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Любимые фильмы'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          )
        ],
      ),
      body: movies.isEmpty
          ? const Center(child: Text('Список фильмов пуст. Добавьте новый!'))
          : ListView.builder(
              itemCount: movies.length,
              itemBuilder: (context, index) {
                final movie = movies[index];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  child: ListTile(
                    leading: movie.imagePath != null && movie.imagePath!.isNotEmpty
                        ? Image.file(
                            File(movie.imagePath!),
                            width: 50,
                            height: 70,
                            fit: BoxFit.cover,
                          )
                        : const Icon(Icons.movie, size: 50),
                    title: Text(movie.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('${movie.year} • ${movie.genre}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: Colors.blue),
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => AddEditMovieScreen(movie: movie),
                              ),
                            );
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => movieProvider.deleteMovie(movie.id),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add),
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddEditMovieScreen()),
          );
        },
      ),
    );
  }
}

class AddEditMovieScreen extends StatefulWidget {
  final Movie? movie;

  const AddEditMovieScreen({super.key, this.movie});

  @override
  State<AddEditMovieScreen> createState() => _AddEditMovieScreenState();
}

class _AddEditMovieScreenState extends State<AddEditMovieScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleController;
  late TextEditingController _yearController;
  late TextEditingController _genreController;
  String? _imagePath;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.movie?.title ?? '');
    _yearController = TextEditingController(text: widget.movie?.year ?? '');
    _genreController = TextEditingController(text: widget.movie?.genre ?? '');
    _imagePath = widget.movie?.imagePath;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _yearController.dispose();
    _genreController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _imagePath = pickedFile.path;
      });
    }
  }

  void _saveMovie() {
    if (_formKey.currentState!.validate()) {
      final movieProvider = Provider.of<MovieProvider>(context, listen: false);
      
      final newMovie = Movie(
        id: widget.movie?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
        title: _titleController.text,
        year: _yearController.text,
        genre: _genreController.text,
        imagePath: _imagePath,
      );

      if (widget.movie == null) {
        movieProvider.addMovie(newMovie);
      } else {
        movieProvider.updateMovie(newMovie);
      }

      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.movie != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Редактировать фильм' : 'Добавить фильм'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              children: [
                GestureDetector(
                  onTap: _pickImage,
                  child: Container(
                    height: 200,
                    width: 140,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: _imagePath != null && _imagePath!.isNotEmpty
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.file(File(_imagePath!), fit: BoxFit.cover),
                          )
                        : const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.add_a_photo, size: 50, color: Colors.grey),
                                Text('Постер', style: TextStyle(color: Colors.grey))
                              ],
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(labelText: 'Название фильма', border: OutlineInputBorder()),
                  validator: (value) => value!.isEmpty ? 'Введите название' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _yearController,
                  decoration: const InputDecoration(labelText: 'Год выпуска', border: OutlineInputBorder()),
                  keyboardType: TextInputType.number,
                  validator: (value) => value!.isEmpty ? 'Введите год' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _genreController,
                  decoration: const InputDecoration(labelText: 'Жанр', border: OutlineInputBorder()),
                  validator: (value) => value!.isEmpty ? 'Введите жанр' : null,
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _saveMovie,
                  style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
                  child: Text(isEditing ? 'Сохранить изменения' : 'Добавить в список'),
                )
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Настройки'),
      ),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('Темная тема'),
            subtitle: const Text('Включить темное оформление приложения'),
            value: themeProvider.isDarkMode,
            onChanged: (value) {
              themeProvider.toggleTheme();
            },
          ),
        ],
      ),
    );
  }
}