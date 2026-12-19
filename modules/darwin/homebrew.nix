{ pkgs, ... }:
{
  homebrew = {
    prefix = if pkgs.stdenv.hostPlatform.isAarch64 then "/opt/homebrew" else "/usr/local";
    enable = true;
    onActivation.cleanup = "zap";
    onActivation.autoUpdate = false;
    onActivation.upgrade = true;
    global = {
      brewfile = true;
    };
    casks = [
      "android-platform-tools"
      "calibre"
      "chatgpt"
      "copilot-cli"
      "exifcleaner"
      "freedom"
      "grammarly-desktop"
      "grok-bot"
      "google-chrome"
      "helium-browser"
      "iina"
      "intellij-idea"
      "itsycal"
      # "kindle-comic-converter"
      # "kindle-previewer"
      "lulu"
      "mullvad-browser"
      # "ollama-app"
      "spokenly"
      "spotify"
      "utm"
      "visual-studio-code"
      "zed"
    ];

    taps = [
      "homebrew/cask"
      "homebrew/core"
      "homebrew/bundle"
      "steipete/tap"
    ];

    brews = [
      "mas"
      "steipete/tap/remindctl"
    ];

    masApps = {
      AmazonKindle = 302584613;
      Bitwarden = 1352778147;
      Bluewallet = 1376878040;
      CookieEditor = 6446215341;
      DeArrow = 6451469297;
      FocusForYoutube = 1514703160;
      FolderQuickLook = 6753110395;
      MicrosoftExcel = 462058435;
      MicrosoftPowerPoint = 462062816;
      MicrosoftWord = 462054704;
      Noir = 1592917505;
      Onedrive = 823766827;
      Passepartout = 1433648537;
      SponsorBlock = 1573461917;
      Tailscale = 1475387142;
      TaperMonkey = 6738342400;
      Telegram = 747648890;
      TheUnarchiver = 425424353;
      WBlock = 6746388723;
      WhatsApp = 310633997;
      Xcode = 497799835;
      # DoGitWork = 6760287404;
    };
  };
}
