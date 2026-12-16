#include <filesystem>
#include <iostream>

int main(int argc, char **argv) {
    if (argc != 2) return 2;
    std::error_code error;
    std::filesystem::path path(argv[1]);
    if (!std::filesystem::create_directories(path, error) || error) return 1;
    if (!std::filesystem::is_directory(path, error) || error) return 1;
    std::cout << path.filename().string() << '\n';
    return 0;
}
