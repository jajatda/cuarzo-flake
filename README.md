# Cuarzo NixOS Flake

A NixOS flake for installing the [Cuarzo Desktop Environment](https://github.com/CuarzoSoftware/Cuarzo) along with its components and applications.

- On **`x86_64-linux`**, the default package (`cuarzo`) uses **prebuilt Arch Linux packages** from the [Open Build Service (`home:cuarzo`)](https://download.opensuse.org/repositories/home:/cuarzo/Arch/x86_64/), patched with `autoPatchelfHook` — no compilation from scratch required.
- On **`aarch64-linux`** (or when selecting `.#cuarzo-from-source`), it builds from source automatically.

## Package Outputs

| Attribute | Description |
| --- | --- |
| `.#cuarzo` (`.#default`) | Full DE + all apps (prebuilt on `x86_64-linux`, built from source on `aarch64-linux`) |
| `.#cuarzo-core-de` | Core DE without optional apps (`Levels Pro`, `AudioBox`, `Retina`, `Calendar`, `Contacts`, `Reminders`, `Mail`) |
| `.#cuarzo-from-source` | Full source build from GitHub with all submodules |

---

## Method 1: Install via NixOS Flake

### `flake.nix`
Replace `<USER>/<REPO>` with your GitHub repository:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    cuarzo.url = "github:<USER>/<REPO>";
    # Avoid `nixpkgs.follows` to prevent library version mismatches with prebuilt binaries
  };

  outputs = { self, nixpkgs, cuarzo, ... }@inputs: {
    nixosConfigurations.<HOST> = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit inputs; };
      modules = [
        ./configuration.nix
        cuarzo.nixosModules.default
      ];
    };
  };
}
```

### `configuration.nix`
```nix
{ pkgs, inputs, ... }: {
  programs.cuarzo = {
    enable = true;

    # Optional (default: true) — install Inter & Noto Color Emoji fonts
    # installFonts = true;

    # Optional — install the core DE only:
    # package = inputs.cuarzo.packages.${pkgs.stdenv.hostPlatform.system}.cuarzo-core-de;
  };
}
```

Apply the configuration:
```bash
sudo nixos-rebuild switch --flake .#<HOST>
```

---

## Method 2: Install via `configuration.nix` (without a system flake)

Make sure flakes are enabled (`nix.settings.experimental-features = [ "nix-command" "flakes" ];`).  
Replace `<USER>/<REPO>` with your GitHub repository:

```nix
{ pkgs, ... }:

let
  cuarzo = builtins.getFlake "github:<USER>/<REPO>";
  system = pkgs.stdenv.hostPlatform.system;
in
{
  imports = [
    cuarzo.nixosModules.default
  ];

  programs.cuarzo = {
    enable = true;

    # Optional — install the core DE only:
    # package = cuarzo.packages.${system}.cuarzo-core-de;
  };
}
```

> **Note:** For reproducible evaluation with `builtins.getFlake`, pin a commit hash (`github:<USER>/<REPO>/<COMMIT>`). When referencing a branch without a commit hash, rebuild with `--impure`:
> ```bash
> sudo nixos-rebuild switch --impure
> ```

---

## Module Options (`programs.cuarzo`)

| Option | Default | Description |
| --- | --- | --- |
| `enable` | `false` | Enables Cuarzo DE, session entry, portals, `cz-doorman` PAM service, systemd user units, and `/usr/...` asset symlinks |
| `package` | `inputs.cuarzo.packages.<system>.cuarzo` | Cuarzo package to install (`cuarzo`, `cuarzo-core-de`, `cuarzo-from-source`, or an `.override` result) |
| `installFonts` | `true` | Installs recommended fonts (`inter` and `noto-color-emoji`) |

### Customizing components via `.override`
Available boolean options on `cuarzo`, `cuarzo-core-de`, and `cuarzo-from-source`:
`withQtCuarzo`, `withPortal`, `withDoorman`, `withLevelsPro`, `withAudioBox`, `withRetina`, `withCalendar`, `withContacts`, `withReminders`, `withMail`, `withIconTheme`.

Example:
```nix
programs.cuarzo.package = inputs.cuarzo.packages.${pkgs.stdenv.hostPlatform.system}.cuarzo.override {
  withLevelsPro = false;
  withAudioBox = false;
};
```

---

## Running Cuarzo

### From a Display Manager (GDM / SDDM / greetd)
After running `nixos-rebuild switch`, log out and select the **Cuarzo** session on the login screen.

### From a TTY
1. Switch to a TTY (e.g. `Ctrl + Alt + F3`) and log in.
2. Run:
   ```bash
   cuarzo-session
   ```
   Or save logs while testing:
   ```bash
   cuarzo-session 2>&1 | tee ~/cuarzo.log
   ```

### Quick test without installing system-wide
```bash
nix build .#cuarzo
./result/bin/cz-crystals
```
*(When running directly before the NixOS module is activated, icons/logos referencing `/usr/share/...` will not be linked yet, and the `org.freedesktop.Notifications` conflict is expected when nested inside another DE.)*

---

## Updating

### Update the prebuilt package manifest (in this flake repo)
```bash
python3 update-prebuilt.py
```

### Update the flake input in your NixOS configuration
```bash
nix flake update cuarzo
sudo nixos-rebuild switch --flake .#<HOST>
```

---

## Troubleshooting

- **Missing icons/logo right after `nixos-rebuild switch` (before reboot):**  
  Because the prebuilt Arch binaries are compiled with `prefix=/usr`, the module creates symlinks for `/usr/share/...` and `/usr/lib/...` via `systemd.tmpfiles.rules`. Run:
  ```bash
  sudo systemctl start systemd-tmpfiles-setup
  ```
- **Want native `/nix/store/...` paths without `/usr/` symlinks:**  
  Set `programs.cuarzo.package` to `cuarzo-from-source` (initial build takes significantly longer since it compiles Skia and all submodules).
