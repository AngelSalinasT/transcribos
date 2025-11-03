#include "audio.hpp"
#include <iostream>
#include <fstream>
#include <cstdlib>
#include <cstring>
#include <algorithm>
#include <random>
#include <sstream>
#include <unistd.h>

// Estructuras para header WAV más robustas
struct WAVHeader {
    char riff[4];           // "RIFF"
    uint32_t file_size;     // Tamaño del archivo - 8
    char wave[4];           // "WAVE"
};

struct WAVFmtChunk {
    char fmt[4];            // "fmt "
    uint32_t fmt_size;      // Tamaño del chunk fmt
    uint16_t format;        // Formato (1 = PCM)
    uint16_t channels;      // Número de canales
    uint32_t sample_rate;   // Frecuencia de muestreo
    uint32_t byte_rate;     // Bytes por segundo
    uint16_t block_align;   // Bytes por muestra
    uint16_t bits_per_sample; // Bits por muestra
};

struct WAVDataChunk {
    char data[4];           // "data"
    uint32_t data_size;     // Tamaño de los datos
};

AudioProcessor::AudioData AudioProcessor::processAudioFile(const std::string& input_path) {
    if (!fileExists(input_path)) {
        throw AudioException("Archivo no encontrado: " + input_path);
    }
    
    if (!isSupportedFormat(input_path)) {
        throw AudioException("Formato no soportado: " + getFileExtension(input_path));
    }
    
    // Si ya es WAV, intentar cargar directamente
    if (isWavFile(input_path)) {
        try {
            auto data = loadWavFile(input_path);
            // Verificar si ya tiene el formato correcto
            if (data.sample_rate == TARGET_SAMPLE_RATE && data.channels == TARGET_CHANNELS) {
                return data;
            }
        } catch (const AudioException&) {
            // Si falla carga directa, proceder con FFmpeg
        }
    }
    
    // Usar FFmpeg para conversión
    return convertWithFFmpeg(input_path);
}

AudioProcessor::AudioData AudioProcessor::loadWavFile(const std::string& path) {
    std::ifstream file(path, std::ios::binary);
    if (!file.is_open()) {
        throw AudioException("No se pudo abrir el archivo WAV: " + path);
    }
    
    // Leer header principal
    WAVHeader header;
    file.read(reinterpret_cast<char*>(&header), sizeof(header));
    
    if (file.gcount() != sizeof(header)) {
        throw AudioException("Archivo WAV incompleto o corrupto");
    }
    
    // Verificar formato WAV básico
    if (std::strncmp(header.riff, "RIFF", 4) != 0 || 
        std::strncmp(header.wave, "WAVE", 4) != 0) {
        throw AudioException("No es un archivo WAV válido");
    }
    
    // Buscar chunk fmt
    WAVFmtChunk fmt_chunk;
    bool fmt_found = false;
    
    while (!fmt_found && file.good()) {
        file.read(reinterpret_cast<char*>(&fmt_chunk), 8); // Solo chunk header
        
        if (std::strncmp(fmt_chunk.fmt, "fmt ", 4) == 0) {
            // Leer resto del chunk fmt
            file.read(reinterpret_cast<char*>(&fmt_chunk.format), fmt_chunk.fmt_size);
            fmt_found = true;
        } else {
            // Saltar este chunk
            file.seekg(fmt_chunk.fmt_size, std::ios::cur);
        }
    }
    
    if (!fmt_found) {
        throw AudioException("No se encontró chunk 'fmt' en archivo WAV");
    }
    
    // Solo soportar PCM por simplicidad
    if (fmt_chunk.format != 1) {
        throw AudioException("Solo se soporta formato PCM en WAV");
    }
    
    // Buscar chunk data
    WAVDataChunk data_chunk;
    bool data_found = false;
    
    while (!data_found && file.good()) {
        file.read(reinterpret_cast<char*>(&data_chunk), sizeof(data_chunk));
        
        if (std::strncmp(data_chunk.data, "data", 4) == 0) {
            data_found = true;
        } else {
            // Saltar este chunk
            file.seekg(data_chunk.data_size, std::ios::cur);
        }
    }
    
    if (!data_found) {
        throw AudioException("No se encontró chunk 'data' en archivo WAV");
    }
    
    AudioData data;
    data.sample_rate = fmt_chunk.sample_rate;
    data.channels = fmt_chunk.channels;
    
    // Archivo procesado correctamente
    
    // Leer datos PCM
    std::vector<uint8_t> raw_data(data_chunk.data_size);
    file.read(reinterpret_cast<char*>(raw_data.data()), data_chunk.data_size);
    
    if (file.gcount() != static_cast<std::streamsize>(data_chunk.data_size)) {
        throw AudioException("Error leyendo datos de audio");
    }
    
    // Convertir a float32
    const size_t num_samples = data_chunk.data_size / (fmt_chunk.bits_per_sample / 8);
    data.pcm_data.reserve(num_samples);
    
    if (fmt_chunk.bits_per_sample == 16) {
        const int16_t* samples = reinterpret_cast<const int16_t*>(raw_data.data());
        for (size_t i = 0; i < num_samples; ++i) {
            data.pcm_data.push_back(static_cast<float>(samples[i]) / 32768.0f);
        }
    } else if (fmt_chunk.bits_per_sample == 32) {
        const int32_t* samples = reinterpret_cast<const int32_t*>(raw_data.data());
        for (size_t i = 0; i < num_samples; ++i) {
            data.pcm_data.push_back(static_cast<float>(samples[i]) / 2147483648.0f);
        }
    } else {
        throw AudioException("Solo se soportan 16 o 32 bits por muestra");
    }
    
    // Convertir a mono si es necesario
    if (data.channels > 1) {
        data.pcm_data = convertToMono(data.pcm_data, data.channels);
        data.channels = 1;
    }
    
    // Resamplear si es necesario
    if (data.sample_rate != TARGET_SAMPLE_RATE) {
        data.pcm_data = resampleIfNeeded(data.pcm_data, data.sample_rate, TARGET_SAMPLE_RATE);
        data.sample_rate = TARGET_SAMPLE_RATE;
    }
    
    data.duration_ms = (data.pcm_data.size() * 1000) / data.sample_rate;
    return data;
}

AudioProcessor::AudioData AudioProcessor::convertWithFFmpeg(const std::string& input_path) {
    if (!checkFFmpegAvailable()) {
        throw AudioException("FFmpeg no está disponible. Instala con: brew install ffmpeg");
    }
    
    std::string temp_path = createTempWavPath();
    std::string command = buildFFmpegCommand(input_path, temp_path);
    
    if (!runFFmpegCommand(command)) {
        cleanupTempFile(temp_path);
        throw AudioException("Error ejecutando FFmpeg para convertir audio");
    }
    
    try {
        auto data = loadWavFile(temp_path);
        cleanupTempFile(temp_path);
        return data;
    } catch (const AudioException& e) {
        cleanupTempFile(temp_path);
        throw;
    }
}

std::string AudioProcessor::createTempWavPath() const {
    // Generar nombre temporal único
    std::random_device rd;
    std::mt19937 gen(rd());
    std::uniform_int_distribution<> dis(1000, 9999);
    
    return "/tmp/estranscribe_" + std::to_string(dis(gen)) + ".wav";
}

void AudioProcessor::cleanupTempFile(const std::string& path) const {
    if (fileExists(path)) {
        std::remove(path.c_str());
    }
}

bool AudioProcessor::checkFFmpegAvailable() const {
    // Intentar ejecutar ffmpeg directamente
    if (std::system("ffmpeg -version > /dev/null 2>&1") == 0) {
        return true;
    }
    // Probar ubicaciones comunes en macOS (Homebrew)
    if (std::system("/opt/homebrew/bin/ffmpeg -version > /dev/null 2>&1") == 0) {
        return true;
    }
    if (std::system("/usr/local/bin/ffmpeg -version > /dev/null 2>&1") == 0) {
        return true;
    }
    return false;
}

std::string AudioProcessor::buildFFmpegCommand(const std::string& input, const std::string& output) const {
    // Determinar ruta de ffmpeg
    std::string ffmpeg_path = "ffmpeg";
    if (std::system("ffmpeg -version > /dev/null 2>&1") != 0) {
        // Si no está en PATH, buscar en ubicaciones comunes
        if (std::system("/opt/homebrew/bin/ffmpeg -version > /dev/null 2>&1") == 0) {
            ffmpeg_path = "/opt/homebrew/bin/ffmpeg";
        } else if (std::system("/usr/local/bin/ffmpeg -version > /dev/null 2>&1") == 0) {
            ffmpeg_path = "/usr/local/bin/ffmpeg";
        }
    }

    std::ostringstream cmd;
    cmd << ffmpeg_path << " -i \"" << input << "\" "
        << "-acodec pcm_s16le "      // PCM 16-bit
        << "-ar " << TARGET_SAMPLE_RATE << " "  // 16kHz
        << "-ac " << TARGET_CHANNELS << " "     // mono
        << "-y \"" << output << "\" "           // sobrescribir
        << "2>/dev/null";                       // suprimir salida
    return cmd.str();
}

bool AudioProcessor::runFFmpegCommand(const std::string& command) const {
    return std::system(command.c_str()) == 0;
}

std::vector<float> AudioProcessor::convertToMono(const std::vector<float>& input, int channels) {
    if (channels == 1) return input;
    
    std::vector<float> output;
    output.reserve(input.size() / channels);
    
    for (size_t i = 0; i < input.size(); i += channels) {
        float sum = 0.0f;
        for (int c = 0; c < channels && (i + c) < input.size(); ++c) {
            sum += input[i + c];
        }
        output.push_back(sum / channels);
    }
    
    return output;
}

std::vector<float> AudioProcessor::resampleIfNeeded(const std::vector<float>& input, 
                                                   int input_rate, int target_rate) {
    if (input_rate == target_rate) return input;
    
    // Resample simple (linear interpolation)
    // Nota: Para producción se recomendaría libsamplerate o similar
    const double ratio = static_cast<double>(target_rate) / input_rate;
    const size_t output_size = static_cast<size_t>(input.size() * ratio);
    
    std::vector<float> output(output_size);
    
    for (size_t i = 0; i < output_size; ++i) {
        const double src_index = i / ratio;
        const size_t index1 = static_cast<size_t>(src_index);
        const size_t index2 = std::min(index1 + 1, input.size() - 1);
        const double fraction = src_index - index1;
        
        if (index1 < input.size()) {
            output[i] = input[index1] * (1.0 - fraction) + input[index2] * fraction;
        }
    }
    
    return output;
}

// Métodos estáticos de utilidad
bool AudioProcessor::isWavFile(const std::string& path) {
    std::string ext = getFileExtension(path);
    std::transform(ext.begin(), ext.end(), ext.begin(), ::tolower);
    return ext == ".wav";
}

bool AudioProcessor::isSupportedFormat(const std::string& path) {
    std::string ext = getFileExtension(path);
    std::transform(ext.begin(), ext.end(), ext.begin(), ::tolower);
    
    return ext == ".wav" || ext == ".mp3" || ext == ".m4a" ||
           ext == ".aac" || ext == ".flac" || ext == ".ogg" ||
           ext == ".opus";
}

std::string AudioProcessor::getFileExtension(const std::string& path) {
    size_t dot_pos = path.find_last_of('.');
    if (dot_pos == std::string::npos) return "";
    return path.substr(dot_pos);
}

bool AudioProcessor::fileExists(const std::string& path) {
    return access(path.c_str(), F_OK) == 0;
}
