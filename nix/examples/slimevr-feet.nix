# Import in a Home Manager configuration with `inputs` in extraSpecialArgs.
{ inputs, ... }:
{
  imports = [ inputs.openvr-walkinplace.homeManagerModules.default ];

  programs.openvr-walkinplace = {
    enable = true;
    settings.walkInPlaceSettings = {
      "walkInPlaceProfiles\\size" = 1;
      "walkInPlaceProfiles\\1\\profileName" = "default";
      "walkInPlaceProfiles\\1\\modelFile" = "default";
      "walkInPlaceProfiles\\1\\wipEnabled" = true;
      "walkInPlaceProfiles\\1\\gameType" = 4; # Thumbstick.
      "walkInPlaceProfiles\\1\\trackHMDVel" = true;
      "walkInPlaceProfiles\\1\\trackHMDRot" = false;
      "walkInPlaceProfiles\\1\\cntrl1Type" = 3;
      "walkInPlaceProfiles\\1\\cntrl2Type" = 3;
      "walkInPlaceProfiles\\1\\cntrl1Idx" = 3;
      "walkInPlaceProfiles\\1\\cntrl2Idx" = 5;
      "walkInPlaceProfiles\\1\\cntrl1Serial" = "human://RIGHT_FOOT";
      "walkInPlaceProfiles\\1\\cntrl2Serial" = "human://LEFT_FOOT";
      "walkInPlaceProfiles\\1\\trkr1Type" = 3;
      "walkInPlaceProfiles\\1\\trkr2Type" = 3;
      "walkInPlaceProfiles\\1\\trkr1Idx" = 3;
      "walkInPlaceProfiles\\1\\trkr2Idx" = 5;
      "walkInPlaceProfiles\\1\\trkr1Serial" = "human://RIGHT_FOOT";
      "walkInPlaceProfiles\\1\\trkr2Serial" = "human://LEFT_FOOT";
    };

    # Optional: add your own recording to the consumer flake, not this repository.
    # models."default.csv" = ./models/default.csv;
  };
}
