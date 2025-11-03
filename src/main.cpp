#include <iostream>
#include <string>
#include <vector>
#include <map>
#include <fstream>
#include <sstream>
#include <algorithm>
#include <thread>
#include <cstdlib>
#include <sys/utsname.h>
#include <chrono>
#include <iomanip>
#include <filesystem>

// whisper.cpp includes
#include "whisper.h"
#include "audio.hpp"

struct Config {
    std::string input_file;
    std::string model_path = "models/ggml-small.bin";
    std::string language = "es";
    bool auto_language = false;
    int threads = 0;  // 0 = auto-detect
    std::string metal_setting = "auto";  // auto/on/off
    std::vector<std::string> output_formats = {"srt", "txt"};
    std::string output_prefix;  // Si vacío, usar nombre base del input
    
    // Parámetros avanzados de whisper
    int max_context = -1;
    float temperature = 0.0f;
    int max_len = 0;
    bool translate = false;
    bool print_timestamps = true;
};

class TranscriptionEngine {
private:
    whisper_context* ctx = nullptr;
    Config config;

public:
    explicit TranscriptionEngine(const Config& cfg) : config(cfg) {}
    
    ~TranscriptionEngine() {
        if (ctx) {
            whisper_free(ctx);
        }
    }
    
    bool initialize() {
        if (!AudioProcessor::fileExists(config.model_path)) {
            std::cerr << "Error: Modelo no encontrado: " << config.model_path << std::endl;
            std::cerr << "Descarga modelos con: ./scripts/download_models.sh" << std::endl;
            return false;
        }
        
        std::cout << "Cargando modelo: " << config.model_path << std::endl;
        
        whisper_context_params cparams = whisper_context_default_params();
        cparams.use_gpu = shouldUseMetal();
        ctx = whisper_init_from_file_with_params(config.model_path.c_str(), cparams);
        
        if (!ctx) {
            std::cerr << "Error: No se pudo cargar el modelo Whisper" << std::endl;
            return false;
        }
        
        return true;
    }
    
    bool transcribeFile() {
        try {
            // Procesar audio
            std::cout << "Procesando audio: " << config.input_file << std::endl;
            AudioProcessor processor;
            auto audio_data = processor.processAudioFile(config.input_file);
            
            std::cout << "Audio cargado: " << audio_data.duration_ms << "ms, "
                      << audio_data.sample_rate << "Hz, " 
                      << audio_data.channels << " canal(es)" << std::endl;
            
            // Configurar parámetros de whisper
            whisper_full_params params = whisper_full_default_params(WHISPER_SAMPLING_GREEDY);
            
            // Configurar idioma
            if (!config.auto_language) {
                params.language = config.language.c_str();
                std::cout << "Idioma forzado: " << config.language << std::endl;
            } else {
                std::cout << "Detección automática de idioma habilitada" << std::endl;
            }
            
            // Configurar hilos
            params.n_threads = config.threads > 0 ? config.threads : getOptimalThreadCount();
            std::cout << "Usando " << params.n_threads << " hilos" << std::endl;
            
            // Metal se configura en el contexto, no en los parámetros de full
            if (shouldUseMetal()) {
                std::cout << "Aceleración Metal habilitada" << std::endl;
            }
            
            // Otros parámetros
            params.print_timestamps = config.print_timestamps;
            params.translate = config.translate;
            params.temperature = config.temperature;
            if (config.max_context > 0) params.n_max_text_ctx = config.max_context;
            if (config.max_len > 0) params.max_len = config.max_len;
            
            // Ejecutar transcripción
            std::cout << "Iniciando transcripción..." << std::endl;
            auto start = std::chrono::high_resolution_clock::now();
            
            int result = whisper_full(ctx, params, audio_data.pcm_data.data(), 
                                    static_cast<int>(audio_data.pcm_data.size()));
            
            auto end = std::chrono::high_resolution_clock::now();
            auto duration = std::chrono::duration_cast<std::chrono::seconds>(end - start);
            
            if (result != 0) {
                std::cerr << "Error durante la transcripción" << std::endl;
                return false;
            }
            
            std::cout << "Transcripción completada en " << duration.count() << " segundos" << std::endl;
            
            // Generar archivos de salida
            return generateOutputFiles();
            
        } catch (const AudioProcessor::AudioException& e) {
            std::cerr << "Error de audio: " << e.what() << std::endl;
            return false;
        } catch (const std::exception& e) {
            std::cerr << "Error: " << e.what() << std::endl;
            return false;
        }
    }

private:
    int getOptimalThreadCount() const {
        int hw_threads = std::thread::hardware_concurrency();
        return std::min(4, hw_threads > 0 ? hw_threads : 4);
    }
    
    bool shouldUseMetal() const {
        if (config.metal_setting == "off") return false;
        if (config.metal_setting == "on") return true;
        
        // Auto: detectar Apple Silicon
        return isAppleSilicon();
    }
    
    bool isAppleSilicon() const {
        utsname system_info;
        if (uname(&system_info) == 0) {
            return std::string(system_info.machine) == "arm64";
        }
        return false;
    }
    
    std::string getOutputBaseName() const {
        if (!config.output_prefix.empty()) {
            return config.output_prefix;
        }
        
        // Obtener nombre base del archivo
        std::string base = config.input_file;
        size_t slash_pos = base.find_last_of('/');
        if (slash_pos != std::string::npos) {
            base = base.substr(slash_pos + 1);
        }
        size_t dot_pos = base.find_last_of('.');
        if (dot_pos != std::string::npos) {
            base = base.substr(0, dot_pos);
        }
        
        // Crear estructura de carpetas organizada
        auto now = std::chrono::system_clock::now();
        auto time_t = std::chrono::system_clock::to_time_t(now);
        auto* tm = std::localtime(&time_t);
        
        // Crear path organizado: transcripciones/año/mes/
        std::string year = std::to_string(1900 + tm->tm_year);
        std::string month = getMonthName(tm->tm_mon);
        
        std::string output_dir = "transcripciones/" + year + "/" + month;
        std::string original_dir = "transcripciones/archivos_originales";
        
        // Crear directorios si no existen
        std::filesystem::create_directories(output_dir);
        std::filesystem::create_directories(original_dir);
        
        // Copiar archivo original a carpeta de archivos originales
        if (std::filesystem::exists(config.input_file)) {
            std::string original_filename = base + std::filesystem::path(config.input_file).extension().string();
            std::string original_path = original_dir + "/" + original_filename;
            
            try {
                if (!std::filesystem::exists(original_path)) {
                    std::filesystem::copy_file(config.input_file, original_path);
                    std::cout << "Archivo original guardado en: " << original_path << std::endl;
                }
            } catch (const std::exception& e) {
                std::cerr << "Advertencia: No se pudo copiar archivo original: " << e.what() << std::endl;
            }
        }
        
        return output_dir + "/" + base;
    }
    
    std::string getMonthName(int month) const {
        const std::vector<std::string> months = {
            "enero", "febrero", "marzo", "abril", "mayo", "junio",
            "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"
        };
        return (month >= 0 && month < 12) ? months[month] : "desconocido";
    }
    
    bool generateOutputFiles() {
        const int n_segments = whisper_full_n_segments(ctx);
        if (n_segments == 0) {
            std::cout << "No se detectó contenido de audio transcribible" << std::endl;
            return true;
        }
        
        std::string base_name = getOutputBaseName();
        
        for (const auto& format : config.output_formats) {
            if (format == "txt") {
                if (!writeTxtFile(base_name + ".txt", n_segments)) return false;
            } else if (format == "srt") {
                if (!writeSrtFile(base_name + ".srt", n_segments)) return false;
            } else if (format == "vtt") {
                if (!writeVttFile(base_name + ".vtt", n_segments)) return false;
            }
        }
        
        return true;
    }
    
    bool writeTxtFile(const std::string& filename, int n_segments) {
        std::ofstream file(filename);
        if (!file.is_open()) {
            std::cerr << "Error creando archivo: " << filename << std::endl;
            return false;
        }
        
        for (int i = 0; i < n_segments; ++i) {
            const char* text = whisper_full_get_segment_text(ctx, i);
            file << text;
            if (i < n_segments - 1) file << " ";
        }
        
        file.close();
        std::cout << "Archivo TXT creado: " << filename << std::endl;
        return true;
    }
    
    bool writeSrtFile(const std::string& filename, int n_segments) {
        std::ofstream file(filename);
        if (!file.is_open()) {
            std::cerr << "Error creando archivo: " << filename << std::endl;
            return false;
        }
        
        for (int i = 0; i < n_segments; ++i) {
            const int64_t t0 = whisper_full_get_segment_t0(ctx, i) * 10;  // a millisegundos
            const int64_t t1 = whisper_full_get_segment_t1(ctx, i) * 10;
            const char* text = whisper_full_get_segment_text(ctx, i);
            
            file << (i + 1) << std::endl;
            file << formatTimestamp(t0) << " --> " << formatTimestamp(t1) << std::endl;
            file << text << std::endl;
            file << std::endl;
        }
        
        file.close();
        std::cout << "Archivo SRT creado: " << filename << std::endl;
        return true;
    }
    
    bool writeVttFile(const std::string& filename, int n_segments) {
        std::ofstream file(filename);
        if (!file.is_open()) {
            std::cerr << "Error creando archivo: " << filename << std::endl;
            return false;
        }
        
        file << "WEBVTT" << std::endl << std::endl;
        
        for (int i = 0; i < n_segments; ++i) {
            const int64_t t0 = whisper_full_get_segment_t0(ctx, i) * 10;
            const int64_t t1 = whisper_full_get_segment_t1(ctx, i) * 10;
            const char* text = whisper_full_get_segment_text(ctx, i);
            
            file << formatTimestamp(t0) << " --> " << formatTimestamp(t1) << std::endl;
            file << text << std::endl;
            file << std::endl;
        }
        
        file.close();
        std::cout << "Archivo VTT creado: " << filename << std::endl;
        return true;
    }
    
    std::string formatTimestamp(int64_t ms) {
        int hours = ms / 3600000;
        int minutes = (ms % 3600000) / 60000;
        int seconds = (ms % 60000) / 1000;
        int milliseconds = ms % 1000;
        
        std::ostringstream oss;
        oss << std::setfill('0') << std::setw(2) << hours << ":"
            << std::setfill('0') << std::setw(2) << minutes << ":"
            << std::setfill('0') << std::setw(2) << seconds << ","
            << std::setfill('0') << std::setw(3) << milliseconds;
        
        return oss.str();
    }
};

void printUsage(const char* program_name) {
    std::cout << "Uso: " << program_name << " [opciones]\n\n";
    std::cout << "Opciones:\n";
    std::cout << "  --in <archivo>           Archivo de audio de entrada (requerido)\n";
    std::cout << "  --model <archivo>        Modelo Whisper (.bin) [default: models/ggml-small.bin]\n";
    std::cout << "  --lang <código>          Idioma forzado [default: es]\n";
    std::cout << "  --auto-lang              Habilitar detección automática de idioma\n";
    std::cout << "  --threads <n>            Número de hilos [default: auto]\n";
    std::cout << "  --metal <modo>           Metal: auto/on/off [default: auto]\n";
    std::cout << "  --output-format <fmt>    Formatos de salida: txt,srt,vtt [default: srt,txt]\n";
    std::cout << "  --out-prefix <prefijo>   Prefijo para archivos de salida\n";
    std::cout << "  --translate              Traducir a inglés\n";
    std::cout << "  --temperature <f>        Temperatura de sampling [default: 0.0]\n";
    std::cout << "  --max-context <n>        Contexto máximo de texto\n";
    std::cout << "  --max-len <n>            Longitud máxima de segmento\n";
    std::cout << "  --help                   Mostrar esta ayuda\n\n";
    std::cout << "Ejemplos:\n";
    std::cout << "  " << program_name << " --in audio.mp3\n";
    std::cout << "  " << program_name << " --in recording.m4a --model models/ggml-medium.bin\n";
    std::cout << "  " << program_name << " --in podcast.wav --auto-lang --threads 8\n";
}

std::vector<std::string> parseOutputFormats(const std::string& formats) {
    std::vector<std::string> result;
    std::istringstream iss(formats);
    std::string format;
    
    while (std::getline(iss, format, ',')) {
        // Trim espacios
        format.erase(0, format.find_first_not_of(" \t"));
        format.erase(format.find_last_not_of(" \t") + 1);
        
        if (format == "txt" || format == "srt" || format == "vtt") {
            result.push_back(format);
        }
    }
    
    return result.empty() ? std::vector<std::string>{"srt", "txt"} : result;
}

int main(int argc, char* argv[]) {
    Config config;
    
    std::cout << "estranscribe v1.0 - Transcripción de audio con Whisper.cpp\n" << std::endl;
    
    // Parsear argumentos
    for (int i = 1; i < argc; ++i) {
        std::string arg = argv[i];
        
        if (arg == "--help" || arg == "-h") {
            printUsage(argv[0]);
            return 0;
        } else if (arg == "--in" && i + 1 < argc) {
            config.input_file = argv[++i];
        } else if (arg == "--model" && i + 1 < argc) {
            config.model_path = argv[++i];
        } else if (arg == "--lang" && i + 1 < argc) {
            config.language = argv[++i];
        } else if (arg == "--auto-lang") {
            config.auto_language = true;
        } else if (arg == "--threads" && i + 1 < argc) {
            config.threads = std::atoi(argv[++i]);
        } else if (arg == "--metal" && i + 1 < argc) {
            config.metal_setting = argv[++i];
        } else if (arg == "--output-format" && i + 1 < argc) {
            config.output_formats = parseOutputFormats(argv[++i]);
        } else if (arg == "--out-prefix" && i + 1 < argc) {
            config.output_prefix = argv[++i];
        } else if (arg == "--translate") {
            config.translate = true;
        } else if (arg == "--temperature" && i + 1 < argc) {
            config.temperature = std::atof(argv[++i]);
        } else if (arg == "--max-context" && i + 1 < argc) {
            config.max_context = std::atoi(argv[++i]);
        } else if (arg == "--max-len" && i + 1 < argc) {
            config.max_len = std::atoi(argv[++i]);
        }
    }
    
    // Validar entrada requerida
    if (config.input_file.empty()) {
        std::cerr << "Error: Se requiere archivo de entrada (--in)\n" << std::endl;
        printUsage(argv[0]);
        return 1;
    }
    
    // Validar metal setting
    if (config.metal_setting != "auto" && config.metal_setting != "on" && config.metal_setting != "off") {
        std::cerr << "Error: --metal debe ser auto, on, o off" << std::endl;
        return 1;
    }
    
    // Ejecutar transcripción
    TranscriptionEngine engine(config);
    
    if (!engine.initialize()) {
        return 1;
    }
    
    if (!engine.transcribeFile()) {
        return 1;
    }
    
    std::cout << "\n✅ Transcripción completada exitosamente" << std::endl;
    return 0;
}