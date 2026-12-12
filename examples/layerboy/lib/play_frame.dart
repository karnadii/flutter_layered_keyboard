/// The shared inset of every game's field border inside the play area.
///
/// All three painters frame their fields at this inset and scale their
/// logical field to fill the framed rectangle exactly, so the border
/// sits at the same place whichever cartridge is inserted.
const double playFrameInset = 6;
