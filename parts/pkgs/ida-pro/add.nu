let base = "/raid/media/torrents/misc/"
let files = ["ida92"]
# let files = ["ida92/ida-pro_92_x64linux.run", "ida92/kg_patch/keygen.js"]
# let files = ["ida93sp1/ida-pro_93_x64linux.run", "ida93sp1/kg_patch/keygen.js"]

let gc_folder = "/nix/var/nix/gcroots/fetch-file"
mkdir $gc_folder

$files | each {|f|
  let full_path = ($base | path join $f)
  let is_dir = (($full_path | path type) == "dir")

  # 1. Add to /nix/store and capture the actual store path
  let store_path = if $is_dir {
    nix-store --add-fixed sha256 --recursive $full_path | str trim
  } else {
    nix-store --add-fixed sha256 $full_path | str trim
  }

  # 2. Get the SRI hash (NAR hash for directories, flat hash for files)
  let hash = if $is_dir {
    nix hash path $full_path | str trim
  } else {
    nix hash file $full_path | str trim
  }

  # 3. Create a valid GC root pointing to /nix/store/...
  ln -sf $store_path $gc_folder

  print $"($hash) ($f)"
}

^eza -lah $gc_folder
