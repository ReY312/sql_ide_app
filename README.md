# SQL IDE App

A Flutter-based SQL IDE designed for non-technical users, featuring natural language query generation powered by AI/LLM integration and Supabase backend.

## Features

- **Natural Language to SQL**: Convert plain English queries into SQL using AI models
- **Multiple LLM Support**: 
  - Local models (Ollama, LlamaDart, ONNX Runtime)
  - API-based models (OpenAI, Anthropic, Google, etc.)
- **Interactive Schema Explorer**: Browse and understand your database structure
- **Visual Data Representation**: Charts and graphs for query results
- **Saved Reports**: Store and reuse frequently used queries
- **PDF Export**: Export query results and reports
- **Real-time Query Execution**: Execute SQL queries against Supabase database
- **Query Explanations**: Understand what your SQL queries do

## Tech Stack

- **Framework**: Flutter 3.0+
- **Backend**: Supabase (PostgreSQL)
- **State Management**: Provider
- **AI/LLM**: 
  - Ollama Dart
  - LlamaDart
  - ONNX Runtime
- **Charts**: FL Chart
- **UI**: Google Fonts, Material Design

## Prerequisites

- Flutter SDK 3.0.0 or higher
- Dart SDK 3.0.0 or higher
- Supabase account and project
- (Optional) Local LLM setup (Ollama, ONNX models)

## Installation

1. Clone the repository:
```bash
git clone <repository-url>
cd sql_ide_app
```

2. Install dependencies:
```bash
flutter pub get
```

3. Set up environment variables:
   - Copy `.env.example` to `.env`
   - Add your Supabase credentials:
```env
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_ANON_KEY=your-anon-key-here
```

4. Set up Supabase database:
   - Run the migrations in `supabase/migrations/` folder
   - Execute `001_initial_schema.sql` to create tables and functions
   - Execute `002_add_column_values_function.sql` for additional functionality

## Running the App

### Web
```bash
flutter run -d chrome
```

### Desktop (Windows/macOS/Linux)
```bash
flutter run -d windows
# or
flutter run -d macos
# or
flutter run -d linux
```

### Mobile (Android/iOS)
```bash
flutter run -d android
# or
flutter run -d ios
```

## Project Structure

```
lib/
├── main.dart                 # App entry point
├── models/                   # Data models
│   ├── saved_report.dart
│   └── trip.dart
├── providers/                # State management
│   ├── llm_provider.dart
│   ├── query_provider.dart
│   ├── saved_reports_provider.dart
│   └── schema_provider.dart
├── screens/                  # UI screens
│   └── home_screen.dart
├── services/                 # Business logic
│   ├── api_llm_service.dart
│   ├── llm_engine_registry.dart
│   ├── local_llm_service.dart
│   ├── model_cache_service.dart
│   ├── pdf_export_service.dart
│   ├── runanywhere_engine.dart
│   └── supabase_helper.dart
├── templates/                # Prompt templates
│   └── sql_prompt_template.dart
└── widgets/                  # Reusable UI components
    ├── chart_widget.dart
    ├── explanation_card.dart
    ├── llm_config_panel.dart
    ├── query_input_widget.dart
    ├── results_widget.dart
    ├── saved_reports_sidebar.dart
    └── schema_explorer.dart
```

## Configuration

### LLM Setup

The app supports multiple LLM backends:

1. **Local Models** (Ollama):
   - Install Ollama from [ollama.ai](https://ollama.ai)
   - Pull a model: `ollama pull llama2`
   - Configure in the LLM settings panel

2. **API Models**:
   - Configure API keys in the LLM settings panel
   - Supported providers: OpenAI, Anthropic, Google, etc.

### Database Schema

The app uses Supabase PostgreSQL with:
- `saved_reports` table for storing user queries
- RPC functions for secure SQL execution
- Row Level Security (RLS) policies

## Usage

1. **Connect to Database**: Configure Supabase credentials in `.env`
2. **Explore Schema**: Use the schema explorer to understand your database structure
3. **Write Natural Language Queries**: Type questions in plain English
4. **Generate SQL**: Let the AI convert your query to SQL
5. **Execute & Visualize**: Run queries and view results as tables or charts
6. **Save Reports**: Store frequently used queries for quick access
7. **Export**: Download results as PDF

## Development

### Running Tests
```bash
flutter test
```

### Building for Production

**Web:**
```bash
flutter build web
```

**Windows:**
```bash
flutter build windows
```

**Android:**
```bash
flutter build apk
# or
flutter build appbundle
```

## Security Notes

- The app uses Supabase RLS for database security
- SQL execution is limited to SELECT queries only
- Anonymous access is enabled for demo purposes (configure RLS policies for production)
- Never commit `.env` file with real credentials

## Contributing

1. Fork the repository
2. Create a feature branch
3. Commit your changes
4. Push to the branch
5. Create a Pull Request

## License

This project is licensed under the author license.

## Support

For issues and questions, please open an issue in the repository.
