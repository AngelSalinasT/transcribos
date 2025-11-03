#pragma once

#include <vector>
#include <string>
#include <memory>
#include <stdexcept>

class AudioProcessor {
public:
    struct AudioData {
        std::vector<float> pcm_data;
        int sample_rate;
        int channels;
        size_t duration_ms;
        
        AudioData() : sample_rate(0), channels(0), duration_ms(0) {}
    };
    
    class AudioException : public std::runtime_error {
    public:
        explicit AudioException(const std::string& message) 
            : std::runtime_error("Audio Error: " + message) {}
    };

    AudioProcessor() = default;
    ~AudioProcessor() = default;
    
    // No copiar (usa unique_ptr internamente)
    AudioProcessor(const AudioProcessor&) = delete;
    AudioProcessor& operator=(const AudioProcessor&) = delete;
    
    // Método principal: convierte cualquier audio a PCM float32 mono 16kHz
    AudioData processAudioFile(const std::string& input_path);
    
    // Utilidades públicas
    static bool isWavFile(const std::string& path);
    static bool isSupportedFormat(const std::string& path);
    static std::string getFileExtension(const std::string& path);
    static bool fileExists(const std::string& path);
    
private:
    // Constantes para whisper.cpp
    static constexpr int TARGET_SAMPLE_RATE = 16000;
    static constexpr int TARGET_CHANNELS = 1;  // mono
    
    // Métodos internos
    AudioData loadWavFile(const std::string& path);
    AudioData convertWithFFmpeg(const std::string& input_path);
    std::string createTempWavPath() const;
    void cleanupTempFile(const std::string& path) const;
    bool checkFFmpegAvailable() const;
    
    // Validación y conversión de datos PCM
    std::vector<float> resampleIfNeeded(const std::vector<float>& input, 
                                      int input_rate, int target_rate);
    std::vector<float> convertToMono(const std::vector<float>& input, int channels);
    
    // Utilidades internas
    bool runFFmpegCommand(const std::string& command) const;
    std::string buildFFmpegCommand(const std::string& input, const std::string& output) const;
};