@tool
extends EditorScript

func _run() -> void:
    var viewport: SubViewport = EditorInterface.get_editor_viewport_2d()
    var img: Image = viewport.get_texture().get_image()

    var folder_path: String = "res://assets/"
    DirAccess.make_dir_recursive_absolute(folder_path)

    var file_name: String = "preview.png"
    var counter: int = 1

    while FileAccess.file_exists(folder_path + file_name):
        file_name = "preview_%03d.png" % counter
        counter += 1

    var full_path: String = folder_path + file_name
    img.save_png(full_path)
    EditorInterface.get_resource_filesystem().scan()
    print("2D Screenshot saved as: " + full_path)
