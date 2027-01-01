extends RefCounted
## English message IDs returned by checkpoint operations, including the writer
## thread. Only these messages can reach the player. Keep validation errors,
## file paths and OS diagnostics out of translated dialogs.

const MESSAGES := {
	"FOLDER_ERROR": "Cannot access the save folder. Check storage and permissions.",
	"ACTIVE": "A game is already active.",
	"CATALOG": "The item catalog is invalid. No save files were opened.",
	"INTERRUPTED": "Saving was interrupted.",
	"READ_FILES": "Cannot read the save files. Check storage and permissions.",
	"NO_RECOVERY": "No recovery is available.",
	"NOT_READY": "The game is not ready to save.",
	"START": "Could not start saving.",
	"FINISH": "Could not finish saving.",
	"CREATE_FOLDER": "Cannot create a save folder here. Choose another location.",
	"CHANGED": "The save folder changed. Restore the original files before retrying.",
	"NUMBERS": "No more save numbers are available.",
	"ANOTHER_GAME": "Another game is saving here. Try a different folder.",
	"PUBLISH": "Cannot finish saving. Check storage and permissions.",
	"UNKNOWN": "The save folder contains an unrecognized checkpoint.",
	"MISSING": "The existing save files are missing. Check the save folder.",

	"READ_ERROR": "Cannot read the saved folder location. Check storage and permissions.",
	"WRITE_ERROR": "Game saved, but the new folder could not be remembered for next time.",
	"UPDATE_LOCATION": "Original folder loaded. Could not update the save location.",
	"SWITCH": "Cannot switch back to the original folder. Check permissions.",
	"LOCATION_CHANGED": "Another game changed the save location. Check the folder or save elsewhere.",

	"UNSUPPORTED": "Unsupported save version.",
	"ENCODE": "Cannot encode this checkpoint within the save size limit.",
	"STORAGE": "Could not finish saving. Check available storage.",
	"VERIFY": "Could not verify the new checkpoint.",
	"DAMAGED": "Incomplete or damaged checkpoint.",

	"NEARBY": "Nearby terrain is unavailable. Retry or return to game and move back.",
	"ARRIVAL": "The previous checkpoint's arrival area has changed.",

	"STANDING": "Saving requires a safe standing tile.",
	"DIALOG": "Could not open the folder picker.",
}
